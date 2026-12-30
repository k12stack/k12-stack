import Foundation

// The Board and Governance Stack's and the Communications Stack's screens on the phone (0301): Command center,
// Workspace, Meeting briefing, Agendas, Meetings, Directives, Policies, Recordings, Closed sessions, Packets, Trustee
// questions, Training, Public page, Law changes, Policy audit and Calendar; and Overview, Compose, Messages, Alerts and
// Audiences. One server function answers each stack's screens (governance_app_screen, communications_app_screen), in
// one shape, so one native view draws them all: a few tiles, sections of records, and the website's own steps.
//
// A step names the function the website calls for that button, what it is given, and the form the website asks. Each
// field says where its answer goes (a path into the call's arguments) and how it is sent. The phone builds the call
// here and sends it as the signed-in person; that function decides again whether the person may. Only the functions
// these screens call are accepted (GovernanceScreens.calls): a step naming anything else is not shown.
//
// Sending to many people: a message or an alert names its audience and counts the people (preview_audience) before
// the last button, and a step that reaches people says so first. Closed sessions are marked private, and nothing on
// these screens goes to Siri, Spotlight, a widget or a notification. This file only reads answers and builds calls.

public enum GovernanceScreens {
    /// The Board and Governance screens, by their website menu name (stacks/manifest.js), in the menu's order.
    public static let governance: [String] = [
        "Command center", "Workspace", "Meeting briefing", "Agendas", "Meetings", "Directives", "Policies", "Recordings",
        "Closed sessions", "Closed papers", "Packets", "Trustee questions", "Grievances", "Training", "Public page", "Law changes",
        "Policy audit", "Calendar", "Records", "Legal holds", "Limits to confirm",
    ]

    /// Every employee's Board screen: the policies the Board adopted (0362). Grievances and Legal holds open for the
    /// person hearing one, or keeping records under one, from the same names above.
    public static let staff: [String] = ["District policies"]

    /// A district's Board pages for the public, families and trustees (0362 to 0364), read by public_board_screen.
    public static let portal: [String] = ["Policies", "Grievance", "Trustee", "Packet"]

    /// Core's lists, to read and to share (0375), read by core_app_screen. Changing them stays on the website.
    public static let core: [String] = ["Org chart", "Job titles", "Approval paths", "Stacks", "Connections", "Outside tools"]

    /// A parent's screens for one child, and a student's own (0553), read by family_screen and student_screen. The server
    /// decides which of them this person has; Class and Work open from a grade or a class.
    public static let family: [String] = [
        "Home", "Grades", "Messages", "Calendar", "Fees and lunch", "Books and devices", "Attendance", "Report cards", "Notices", "Forms",
        "Bus", "Discipline", "Teaching materials", "Registration", "Family", "School news", "Class", "Work",
    ]
    /// One applicant, opened from My hiring or Hiring (0875), read by hr_app_application.
    public static let hiring: [String] = ["Applicant"]
    public static let student: [String] = ["To do", "Classes", "Calendar", "Books and devices", "Fees and lunch", "Class", "Work"]

    /// Whether a screen name is one this view draws for a stack, so a tile or a row can open it in place.
    public static func draws(_ stack: String, _ screen: String) -> Bool {
        switch stack {
        case "governance": return governance.contains(screen) || staff.contains(screen)
        case "communications": return communications.contains(screen)
        case "portal": return portal.contains(screen)
        case "core": return core.contains(screen)
        case "hiring": return hiring.contains(screen)
        case "family": return family.contains(screen)
        case "student": return student.contains(screen)
        default: return shared[stack]?.contains(screen) ?? false
        }
    }

    /// The Communications screens, by their website menu name.
    public static let communications: [String] = ["Overview", "Compose", "Messages", "Alerts", "Audiences"]

    /// The functions these screens may call: the website's own for each button, and nothing else.
    public static let calls: Set<ServerCall> = [
        .add_impact_obligation, .answer_trustee_question, .approve_alert_template, .approve_message, .attach_item_document,
        .build_board_packet, .cancel_message, .change_closed_record, .confirm_posting, .correct_segment, .decide_policy_finding,
        .draft_message, .draft_minutes, .edit_minutes, .file_closed_record, .file_policy, .hold_meeting, .link_finding_revision, .load_transcript,
        .mark_item_ready, .move_impact, .move_policy_revision, .note_item_outcome, .open_closed_record, .place_agenda_item,
        .preview_audience, .publish_agenda, .publish_board_packet, .raise_policy_finding, .record_item_review,
        .record_minutes_approval, .record_motion, .record_policy_action, .record_policy_review, .record_trustee_training,
        .reopen_agenda, .run_policy_audit, .save_agenda_item, .save_agenda_section, .save_board_meeting, .save_board_member,
        .save_class_notices, .save_directive, .save_impact, .save_law_change, .save_mark, .save_message_version, .save_non_business_day,
        .save_obligation, .save_policy, .save_policy_revision, .save_priority, .save_recording, .save_training_requirement,
        .send_alert, .send_revision_to_board, .set_aside_law_change, .set_impact_policy, .set_minutes_status,
        .set_trustee_access, .strike_mark, .strike_motion, .strike_trustee_training, .submit_message, .verify_law_change,
        .withdraw_agenda_item, .withdraw_board_packet,
        // Communications: a language approved, alerts and saved audiences written here (0818)
        .approve_message_version, .save_alert_template, .save_comm_audience, .remove_comm_audience,
        // Papers, policy, grievances, records and holds (0362 to 0364)
        .acknowledge_hold, .add_grievance_file, .add_hold_custodians, .add_my_grievance_file, .approve_destruction,
        .approve_legal_change, .ask_trustee_question, .assign_grievance, .assign_legal_role, .board_paper,
        .cancel_destruction, .classify_records, .confirm_copy_destroyed, .decide_district_grievance, .end_legal_role,
        .enter_grievance, .enter_grievance_appeal, .execute_destruction, .extend_hold_scope, .file_closed_paper,
        .file_public_grievance, .grievance_file, .my_grievance_file, .my_grievance_step, .note_grievance,
        .open_closed_paper, .place_hold, .propose_legal_change, .record_grievance_hearing, .release_closed_paper,
        .release_hold, .remove_closed_paper, .request_destruction, .review_hold, .send_grievance_back,
        .set_grievance_hearing, .set_grievance_named, .set_policy_public, .step_aside_from_grievance, .trustee_closed_paper,
        .trustee_paper, .withdraw_trustee_question,
        // Counsel confirms a count or a limit (0375)
        .decide_student_limit,
        // Shared screens (0450). Business and Finance is view only on the phone, so none of its steps is here.
        .start_enrollment_outlook, .change_enrollment_figure, .save_enrollment_births, .share_enrollment_outlook,
        .save_field_report, .sign_field_report, .add_field_report_note, .save_field_item, .fix_field_item,
        .close_field_item, .withdraw_field_item, .add_project_file, .save_site_meeting, .save_site_action,
        .finish_site_action, .save_site_material, .add_drawing_sheet, .share_drawing_sheet, .add_drawing_mark,
        .remove_drawing_mark, .save_model_link, .remove_model_link, .invite_contractor, .change_contractor_access,
        .resend_contractor_invite, .save_sub_payment,
        .save_facility_need, .close_facility_need, .find_facility_needs, .save_unit_cost, .save_capital_plan,
        .set_plan_money, .pick_plan_need, .share_capital_plan, .save_campus_capacity, .save_facility_plan_part,
        .remove_facility_plan_part, .record_plan_presentation, .save_project_cash, .load_schedule, .mark_key_date,
        .start_closeout, .save_closeout_item, .decide_closeout_item, .save_handover_equipment, .hand_over_equipment,
        .start_attendance_map, .save_attendance_area, .remove_attendance_area, .load_attendance_areas, .put_away_attendance_map,
        .adopt_attendance_map, .count_homes_into_blocks,
        // Families (0551 to 0553), and what staff do beside them. A payment here is practice: no card is asked for (0552).
        .write_to_teacher, .write_to_family, .write_to_a_family, .pause_family_thread, .start_family_payment, .finish_practice_payment,
        .add_student_charge, .close_student_charge, .lunch_below_zero_file, .save_school_event, .cancel_school_event, .send_registration, .start_registration,
        .report_absence, .acknowledge_progress_notice, .send_family_form, .request_material_review, .invite_family,
        .change_family_access, .cancel_family_invitation, .ask_transfer, .answer_transfer, .withdraw_transfer,
        // What a teacher adds so a class works for everyone (0682)
        .save_file_words, .fix_class_words,
        // Picture sign-in for a class of young children (0692)
        .save_picture_class, .set_child_picture, .new_picture_badge, .stop_picture_badge, .let_picture_try, .give_picture_badge,
        .set_child_voice, .open_picture_device, .close_picture_devices, .picture_badge_sheet,
        // Human Resource (0570 to 0575). Making pay rates from a pay plan stays on the website, with the other money steps.
        .answer_my_contract, .answer_offer_request, .answer_resignation, .approve_job_description,
        .approve_loaded_postings, .approve_pay_plan, .change_applicants, .change_contract_season,
        .close_contract_season, .close_service_year, .comment_job_description, .contract_board_paper,
        .contract_paper, .copy_pay_plan, .decide_position, .issue_service_record, .job_description_paper,
        .link_job_description, .move_application, .open_contract_season, .place_people, .place_person,
        .put_away_pay_plan, .recommend_all_contracts, .recommend_contract, .record_contract_board,
        .record_contract_notice, .record_departure_notice, .record_paper_contract, .record_registry_check,
        .remove_service_year, .request_position, .review_contracts, .save_contract_words, .save_job_description,
        .save_pay_plan, .save_pay_plan_line, .save_pay_stipend, .save_service_request, .save_service_year,
        .training_pick_add, .training_pick_remove, .training_status_file, .training_session_save, .training_session_cancel, .training_sign_up, .training_give_up,
        .training_sign_in, .training_mark_here, .training_session_finish, .training_transcript_paper, .training_roster_paper,
        .record_training, .screen_application, .send_contracts, .send_resignation, .service_record_paper, .set_retiree,
        .sign_my_job_description, .submit_pay_plan, .take_back_position_request, .take_back_resignation,
        .verify_service_years,
        // New hire papers, the I-9, personnel files and the State's list of new hires (0870 to 0874). A whole Social Security
        // number or account number is never asked for here: those are typed on My HR, into their own locked place.
        .complete_onboarding_item, .file_w4, .i9_name_person, .i9_section1, .i9_section2, .i9_supplement_b, .i9_reopen,
        .start_hire_papers, .hire_notice_add, .hire_notice_end, .hire_notice_send, .mark_new_hire_reported,
        .personnel_file_add, .personnel_file_open, .personnel_file_take_out, .personnel_kind_save, .personnel_kinds_start,
        // One applicant (0875): what the hiring manager and the interview panel do. Offers, hires and letters stay on the website.
        .hr_app_application_file, .schedule_interview, .update_interview, .score_interview, .add_application_note,
        .add_reference, .request_reference, .record_reference,
        // Raises, benefits and the 1095-C (0616 to 0618). Adding a raise to the budget and settling a deduction stay on the website.
        .save_raise_option, .set_raise_for_plan, .take_out_raise_option, .choose_raise_option,
        .share_raise_option, .save_benefit_year, .save_benefit_plan, .take_out_benefit_plan,
        .open_benefit_year, .close_benefit_sign_up, .check_benefits, .accept_plain_benefits,
        .save_my_family, .take_off_my_family, .start_my_life_event, .drop_my_choices,
        .choose_my_benefit, .send_my_benefits, .save_health_form_year, .fix_health_months,
        .undo_health_fixes, .finish_health_forms, .health_form_paper,
        // Shop (0620): a cart and a request. Price lists and vendor sign-ins are view only here.
        .add_to_cart, .buy_again, .change_cart_line, .send_cart,
        // District tests (0680)
        .create_district_test, .save_district_test_days, .change_district_test_places, .give_district_test, .take_back_district_test,
        .release_district_results, .put_away_district_test, .set_district_test_category, .publish_assignment,
        // Master courses (0681)
        .create_master_course, .add_master_followers, .follow_master_course, .stop_following, .send_master_changes,
        .take_district_version, .put_away_master_course,
        // Class lists from the student system, grades back to it, and how students sign in (0690)
        .ask_class_lists, .decide_class_lists, .match_in_student_system, .try_sample_class_lists, .send_grades, .decide_grade_send,
        .grade_file, .save_student_system, .save_student_sign_in,
        // Outside tools, live class and checks (0694, 0695)
        .lti_begin_launch, .join_class_meeting, .save_class_meeting, .stop_class_meeting, .ask_for_tool, .answer_tool_request, .approve_lti_tool,
        .stop_lti_tool, .set_lti_tool_status, .set_lti_tool_more, .save_lti_tool, .set_lms_connection, .request_lti_deletion, .mark_video_captions,
        .set_outside_check,
        // The district's own walkthrough forms (0833)
        .elevate_walk_form_save, .elevate_walk_question_save, .elevate_walk_question_move, .elevate_walk_question_remove, .elevate_walk_form_status,
        // Procedures and an asset's upkeep (0820)
        .save_work_procedure, .set_work_procedure_use, .save_asset_schedule, .end_asset_schedule,
        // Inspection checklists and places (0821)
        .save_inspection_checklist, .set_inspection_checklist_use, .save_inspection_point, .set_inspection_point_use,
        // One asset: a new job on it, changing it, retiring it (0822)
        // and the calendar: a time and a person for a job (0823)
        .plan_work_order, .update_work_order,
        .create_work_order, .change_asset, .retire_asset, .return_asset,
        // Loaners (0825)
        .hand_out_loaner, .take_back_loaner, .open_repair_ticket,
        // Who a new ticket goes to (0827)
        .save_ticket_rule, .remove_ticket_rule,
        // Give out work (0828)
        .set_work_order_crew, .join_work_orders, .update_many_work_orders,
    ]

    /// The screens of 0362 to 0364 and 0375 a to-do can open by its website link, with the record it names.
    static let deskScreens = ["Closed papers", "Grievances", "Records", "Legal holds", "Limits to confirm", "District policies"]

    /// "#/governance/records?r=request:1" or "#/campus/legal-holds" as the phone's own screen; nil for any other link.
    public static func desk(_ link: String?) -> Open? {
        guard let link else { return nil }
        let halves = link.split(separator: "?", maxSplits: 1).map(String.init)
        guard let place = halves.first, let stack = ["#/governance/", "#/campus/"].first(where: { place.hasPrefix($0) }) else { return nil }
        let slug = String(place.dropFirst(stack.count))
        guard let screen = deskScreens.first(where: { $0.lowercased().replacingOccurrences(of: " ", with: "-") == slug }) else { return nil }
        var ref: String?
        if halves.count == 2 {
            var parts = URLComponents()
            parts.percentEncodedQuery = halves[1]
            ref = parts.queryItems?.first { $0.name == "r" }?.value
        }
        return Open(screen: screen, ref: ref)
    }

    /// The reader for a stack's screens, or nil for a stack these screens are not.
    public static func reader(_ stack: String) -> ServerCall? {
        switch stack {
        case "governance": return .governance_app_screen
        case "communications": return .communications_app_screen
        case "portal": return .public_board_screen
        case "core": return .core_app_screen
        case "hiring": return .hr_app_application
        case "family": return .family_screen
        case "student": return .student_screen
        default: return shared[stack] == nil ? nil : ServerCall.shared_screen
        }
    }

    /// The screens of other stacks that the server describes once for the website and the phone (0450, shared_screen),
    /// by stack and website menu name. app/tests/shared-screen.test.mjs holds this to the migrations' own list.
    public static let shared: [String: [String]] = [
        "business_office": ["Budget book", "Monthly picture", "Forecast", "Cash flow", "Similar districts", "Sealed bids", "Price lists", "Vendor sign-ins", "Positions to fund", "Benefit deductions"],
        "projects": ["Daily reports", "Site items", "Drawings", "Site meetings", "Materials", "Contractors", "Schedule", "Closeout",
                     "Project cash", "Capital plan", "Facility plan"],
        "student_records": ["Enrollment outlook", "Attendance areas", "School events", "Fees and lunch"],
        "learning": ["Family messages", "District tests", "Master courses", "Easy for everyone", "Falling behind", "Class notices", "Class lists and grades", "Picture sign-in",
                     "Outside tools", "Live class"],
        "hr": ["Hiring desk", "Job descriptions", "New hires", "I-9 forms", "Personnel files", "Contracts", "Pay plans", "Raise options", "Service records", "Benefits", "Health coverage forms",
               "Required training"],
        "elevate": ["Walkthrough forms"],
        "campus": ["My papers", "My job", "My benefits", "Shop", "Training", "Staffing"],
        "work_orders": ["Give out work", "Calendar", "Assets and PM", "Procedures", "Checklists"],
        "technology": ["Loaners", "Ticket rules", "Procedures"],
    ]

    /// The arguments for a screen: its record (ref) and a search (q), when there are any. A shared screen names its
    /// stack too: one function answers for all of them.
    public static func args(screen: String, ref: String? = nil, q: String? = nil, stack: String? = nil) -> JSONValue {
        var out: [String: JSONValue] = ["p_screen": .string(screen), "p_ref": opt(ref), "p_q": opt(q)]
        if let stack, shared[stack] != nil { out["p_stack"] = .string(stack) }
        return .object(out)
    }

    /// The arguments for one of a district's public Board pages.
    public static func portalArgs(district: String, screen: String, ref: String? = nil, q: String? = nil) -> JSONValue {
        .object(["p_district": .string(district), "p_screen": .string(screen), "p_ref": opt(ref), "p_q": opt(q)])
    }

    static func opt(_ text: String?) -> JSONValue {
        guard let t = text?.trimmingCharacters(in: .whitespacesAndNewlines), !t.isEmpty else { return .null }
        return .string(t)
    }

    // MARK: The answer

    /// A color the website uses for a state: good, needs attention, or a problem.
    public enum Tone: String, Sendable, Equatable {
        case ok, warn, bad, none

        init(_ json: JSONValue?) { self = Tone(rawValue: json?.string ?? "") ?? .none }
    }

    /// Another screen of the same stack, or one of its records, that a tile or a row opens.
    public struct Open: Sendable, Equatable, Hashable {
        public var screen: String?
        public var ref: String?

        public init(screen: String? = nil, ref: String? = nil) {
            self.screen = screen
            self.ref = ref
        }

        init?(_ json: JSONValue?) {
            guard let json, json.object != nil else { return nil }
            screen = GovernanceScreens.text(json["screen"])
            ref = GovernanceScreens.text(json["ref"])
            if screen == nil && ref == nil { return nil }
        }
    }

    public struct Option: Sendable, Equatable, Hashable, Identifiable {
        public var value: String
        public var label: String
        public var id: String { value }

        public init(_ value: String, _ label: String? = nil) {
            self.value = value
            self.label = label ?? value
        }

        static func list(_ json: JSONValue?) -> [Option] {
            (json?.array ?? []).compactMap { o in
                if let w = o.string { return Option(w) }
                guard let v = o["value"]?.text else { return nil }
                return Option(v, GovernanceScreens.text(o["label"]))
            }
        }
    }

    public struct Tile: Sendable, Equatable, Identifiable {
        public var label: String
        public var value: String
        public var detail: String?
        public var tone: Tone
        public var open: Open?
        public var id: String { label }

        public init(label: String, value: String, detail: String? = nil, tone: Tone = .none, open: Open? = nil) {
            self.label = label
            self.value = value
            self.detail = detail
            self.tone = tone
            self.open = open
        }
    }

    public struct Fact: Sendable, Equatable, Identifiable {
        public var label: String
        public var value: String
        public var id: String { label }
    }

    public struct Line: Sendable, Equatable, Identifiable {
        public var index: Int
        public var title: String
        public var detail: String?
        public var value: String?
        public var id: Int { index }
    }

    /// One field of a step's form, and where its answer goes.
    public struct Field: Sendable, Equatable, Identifiable {
        public enum Kind: String, Sendable, Equatable {
            case text, long, number, date, datetime, time, choice, yesno, url, email, sha256
        }

        public var name: String
        public var label: String
        public var kind: Kind
        public var required: Bool
        public var value: String
        public var help: String
        public var options: [Option]
        /// What a blank choice is called, such as "No one yet".
        public var none: String?
        /// Where the answer goes: a dotted path into the call's arguments (p_fields.title), or two names for a pair.
        public var arg: String
        /// How it is sent: text, number, int, bool, list, seconds, iso, flag, push, add or pair.
        public var sendAs: String
        /// What a blank answer sends: null (nil here), an empty word ("empty") or nothing ("omit").
        public var blank: String?
        /// For flag, the word added to the list; for push, the object a vote or a mark is added to.
        public var item: JSONValue?
        public var key: String?
        /// Shown, and sent, only when another field has this answer.
        public var whenField: String?
        public var whenIs: String?
        public var id: String { name }

        public init(name: String, label: String, kind: Kind = .text, required: Bool = false, value: String = "", help: String = "",
                    options: [Option] = [], none: String? = nil, arg: String? = nil, sendAs: String = "text", blank: String? = nil,
                    item: JSONValue? = nil, key: String? = nil, whenField: String? = nil, whenIs: String? = nil) {
            self.name = name
            self.label = label
            self.kind = kind
            self.required = required
            self.value = value
            self.help = help
            self.options = options
            self.none = none
            self.arg = arg ?? name
            self.sendAs = sendAs
            self.blank = blank
            self.item = item
            self.key = key
            self.whenField = whenField
            self.whenIs = whenIs
        }

        init?(_ json: JSONValue, lists: [String: [Option]]) {
            guard let name = GovernanceScreens.text(json["name"]) else { return nil }
            self.name = name
            label = GovernanceScreens.text(json["label"]) ?? name
            kind = Kind(rawValue: json["kind"]?.string ?? "text") ?? .text
            required = json["required"]?.bool ?? false
            value = json["value"]?.text ?? ""
            help = GovernanceScreens.text(json["help"]) ?? ""
            if let list = json["list"]?.string {
                options = lists[list] ?? []
            } else {
                options = Option.list(json["options"])
            }
            none = GovernanceScreens.text(json["none"])
            arg = GovernanceScreens.text(json["arg"]) ?? name
            sendAs = json["as"]?.string ?? "text"
            blank = json["blank"]?.string
            item = json["item"]
            key = json["key"]?.string
            whenField = json["when"]?["field"]?.string
            whenIs = json["when"]?["is"]?.string
        }

        /// Whether the field is asked, given the other answers.
        public func asked(_ values: [String: String]) -> Bool {
            guard let whenField else { return true }
            return (values[whenField] ?? "") == (whenIs ?? "")
        }
    }

    /// A count to take before the last button, such as the people in an audience.
    public struct Check: Sendable, Equatable {
        public var call: ServerCall
        public var args: JSONValue
        /// Argument name to field name, for the answers the count is taken with.
        public var from: [String: String]
    }

    /// One fact shown from a step's reply, such as where a closed-session record is kept.
    public struct Reveal: Sendable, Equatable {
        public var label: String
        public var key: String
    }

    /// One of the website's steps: its button, the function it calls, and its form.
    public struct Action: Sendable, Equatable, Identifiable {
        public enum Kind: String, Sendable, Equatable {
            /// A form, or a button that runs at once when there is nothing to ask or confirm.
            case form
            /// A document chosen on the phone is filed (file_document) and attached by the call.
            case attach
            /// A caption file read on the phone into captions for load_transcript.
            case captions
            /// The answer is shown: a closed-session record opened, and logged.
            case reveal
            /// A paper: the reply says where it is stored, and the phone opens it.
            case paper
            /// A paper the server writes as a list of blocks (0570): the phone makes it a PDF to print, save or send.
            case print
            /// A file chosen on the phone goes to a private place the server names, then the call files it.
            case upload
            /// A stored file is removed first, then the call writes down that it is gone.
            case erase
            /// A text file read on the phone, such as a project schedule, and sent whole to the call that reads it (0471).
            case textfile
            /// A file the server writes as words (0690), kept on the phone only while it is open, to save or send.
            case savefile
            /// Opens a class of young children on this device (0692). The person is signed out here first.
            case classHere = "picture_open"
            /// The reply holds an address to open: an outside tool (0694) or a live class (0695).
            case launch
        }

        /// What a file is for, so the server can say where it goes.
        public struct Place: Sendable, Equatable {
            public var kind: String
            public var ref: String
            public var district: String?

            init?(_ json: JSONValue?) {
                guard let kind = GovernanceScreens.text(json?["kind"]), let ref = GovernanceScreens.text(json?["ref"]) else { return nil }
                self.kind = kind
                self.ref = ref
                district = GovernanceScreens.text(json?["district"])
            }

            /// The function that names the place, and what it is given.
            public func asks(sha256: String, ext: String) -> (ServerCall, JSONValue) {
                if kind == "my_grievance" {
                    return (.my_grievance_file_path, .object(["p_district": GovernanceScreens.opt(district), "p_id": .string(ref),
                                                              "p_sha256": .string(sha256), "p_ext": .string(ext)]))
                }
                if kind == "personnel" {
                    return (.personnel_file_path, .object(["p_person": .string(ref), "p_sha256": .string(sha256), "p_ext": .string(ext)]))
                }
                return (.board_file_path, .object(["p_kind": .string(kind), "p_ref": .string(ref), "p_sha256": .string(sha256), "p_ext": .string(ext)]))
            }
        }

        public var id: String
        public var label: String
        public var call: ServerCall
        public var args: JSONValue
        public var fields: [Field]
        public var kind: Kind
        public var title: String
        public var intro: String?
        public var submit: String
        /// Said before anything runs, for a step that publishes, sends, removes or reaches people.
        public var confirm: String?
        public var done: String
        public var doneElse: String?
        public var style: String?
        /// Why the step can't be taken yet, said beside the button.
        public var disabled: String?
        public var check: Check?
        /// For a record that is opened: what is shown from the reply, label and key.
        public var reveal: [Reveal]
        public var link: URL?
        /// What the link is called, such as the federal form it leads to.
        public var linkLabel: String?
        public var documentKind: String?
        /// For an upload, what the file is for; for an erase, the stored file to remove.
        public var place: Place?
        public var file: StoredFile?
        /// For a text file: what the button is called, and the arguments its words and its name go in.
        public var fileLabel: String = "File"
        public var textArg: String = "p_text"
        public var nameArg: String = "p_file"
        /// Whether the step may wait on the phone for a signal (Outbox.mayWait), such as a daily report from a job site.
        public var offline: Bool

        public static func == (a: Action, b: Action) -> Bool {
            a.id == b.id && a.label == b.label && a.call == b.call && a.args == b.args && a.fields == b.fields && a.confirm == b.confirm
        }

        init?(_ json: JSONValue, lists: [String: [Option]]) {
            guard let call = json["call"]?.string.flatMap(ServerCall.init(rawValue:)), GovernanceScreens.calls.contains(call),
                  let label = GovernanceScreens.text(json["label"]) else { return nil }
            self.call = call
            self.label = label
            id = GovernanceScreens.text(json["id"]) ?? label
            args = json["args"]?.object != nil ? json["args"]! : .object([:])
            fields = (json["fields"]?.array ?? []).compactMap { Field($0, lists: lists) }
            kind = Kind(rawValue: json["kind"]?.string ?? "form") ?? .form
            title = GovernanceScreens.text(json["title"]) ?? label
            intro = GovernanceScreens.text(json["intro"])
            submit = GovernanceScreens.text(json["submit"]) ?? label
            confirm = GovernanceScreens.text(json["confirm"])
            done = GovernanceScreens.text(json["done"]) ?? "Done."
            doneElse = GovernanceScreens.text(json["done_else"])
            style = json["style"]?.string
            disabled = GovernanceScreens.text(json["disabled"])
            if let c = json["check"], let checkCall = c["call"]?.string.flatMap(ServerCall.init(rawValue:)), GovernanceScreens.calls.contains(checkCall) {
                var from: [String: String] = [:]
                for (k, v) in c["from"]?.object ?? [:] { if let f = v.string { from[k] = f } }
                check = Check(call: checkCall, args: c["args"]?.object != nil ? c["args"]! : .object([:]), from: from)
            } else {
                check = nil
            }
            reveal = (json["reveal"]?.array ?? []).compactMap { pair in
                guard let items = pair.array, items.count == 2, let l = items[0].string, let k = items[1].string else { return nil }
                return Reveal(label: l, key: k)
            }
            link = GovernanceScreens.text(json["link"]).flatMap(GovernanceScreens.safeLink)
            linkLabel = GovernanceScreens.text(json["link_label"])
            documentKind = GovernanceScreens.text(json["document_kind"])
            place = Place(json["place"])
            file = StoredFile(json["file"])
            fileLabel = GovernanceScreens.text(json["file_label"]) ?? "File"
            textArg = GovernanceScreens.text(json["text_arg"]) ?? "p_text"
            nameArg = GovernanceScreens.text(json["name_arg"]) ?? "p_file"
            offline = json["offline"]?.bool ?? false
            // A step whose file has no place, or whose place is not one, can't be taken whole: it is not shown.
            if kind == .upload && place == nil || kind == .erase && file == nil { return nil }
        }

        /// A step with nothing to ask, nothing to confirm and nothing to pick runs as soon as it is pressed.
        public var runsAtOnce: Bool {
            (kind == .form || kind == .launch || givesPaper) && fields.isEmpty && confirm == nil && check == nil && disabled == nil
        }

        /// An approval whose words are read first (0818): they are shown at reading size, not as a small note.
        public var readsFirst: Bool {
            call == .approve_message || call == .approve_message_version || call == .approve_alert_template
        }

        /// The step with "{new}" made into a mark of this one attempt, so sending its form again after a lost reply does it once.
        public func once() -> Action {
            var made = self
            var object = args.object ?? [:]
            for (key, value) in object where value.string == "{new}" { object[key] = .string(UUID().uuidString.lowercased()) }
            made.args = .object(object)
            return made
        }

        /// Whether taking the step opens a paper.
        public var givesPaper: Bool { kind == .paper || kind == .print || kind == .savefile }
        /// A written file's name and words. The name keeps letters, numbers, dots and dashes, so it can't lead anywhere else.
        public static func written(_ reply: JSONValue) -> (name: String, words: String)? {
            guard let words = reply["text"]?.string, let given = reply["name"]?.string else { return nil }
            let name = String(given.map { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-" || $0 == ".") ? $0 : "-" }.prefix(120))
            return (name.hasSuffix(".csv") && !name.hasPrefix(".") ? name : "file.csv", words)
        }
        public var destructive: Bool { style == "destructive" }
        public var primary: Bool { style == "primary" }
    }

    public struct Row: Sendable, Equatable, Identifiable {
        public var id: String
        public var title: String
        public var detail: String?
        public var value: String?
        public var status: String?
        public var tone: Tone
        public var facts: [Fact]
        public var lines: [Line]
        /// A long text, such as minutes, an agenda or a policy, shown in full when the record is opened.
        public var body: String?
        public var link: URL?
        public var linkLabel: String
        public var open: Open?
        public var actions: [Action]
        /// The photos and files on the record, each opened on the phone.
        public var files: [RecordFile] = []
        /// A message whose reader has another language (0683): the phone offers to translate it, on the phone.
        public var translate: OtherLanguage? = nil

        /// Whether opening the record shows anything more than its row.
        public var hasMore: Bool { !files.isEmpty || !facts.isEmpty || !lines.isEmpty || body != nil || !actions.isEmpty || link != nil }
    }

    /// The language some words are in, and the one their reader has.
    public struct OtherLanguage: Sendable, Equatable {
        public var from: AppLanguage
        public var to: AppLanguage

        init?(_ json: JSONValue?) {
            guard let from = json?["from"]?.string.flatMap(AppLanguage.init(rawValue:)), let to = json?["to"]?.string.flatMap(AppLanguage.init(rawValue:)), from != to else { return nil }
            self.from = from
            self.to = to
        }
    }

    public struct Section: Sendable, Equatable, Identifiable {
        public var index: Int
        public var title: String
        public var footer: String?
        public var empty: String?
        /// Words that stand for the section, such as what the law says.
        public var text: String?
        public var rows: [Row]
        public var actions: [Action]
        /// Whole words to read where they stand, such as messages and directions, not a list to open one by one (0551).
        public var read = false
        public var id: Int { index }
    }

    /// The record a screen shows, chosen from a list, such as the meeting on Agendas.
    public struct Pick: Sendable, Equatable {
        public var label: String
        public var ref: String?
        /// What choosing nothing shows, such as "All messages"; nil when something must be chosen.
        public var none: String?
        public var options: [Option]
    }

    public struct Search: Sendable, Equatable {
        public var prompt: String
        public var q: String?
    }

    /// A drawing sheet with its marks in a layer of their own (0461): where the file is, the marks, and the steps for a new one.
    public struct Drawing: Sendable, Equatable {
        public struct Mark: Sendable, Equatable, Identifiable {
            public var id: String
            public var page: Int
            public var isPin: Bool
            /// Each place as a share of the page, 0 to 1 from the top left, the way the website keeps it.
            public var points: [Place]
            public var words: String
            public var tone: Tone
        }

        public struct Place: Sendable, Equatable {
            public var x: Double
            public var y: Double
            public init(x: Double, y: Double) {
                self.x = min(1, max(0, x))
                self.y = min(1, max(0, y))
            }
        }

        public var id: String
        public var title: String
        public var path: String
        public var marks: [Mark]
        public var pin: Action?
        public var draw: Action?

        init?(_ json: JSONValue?, lists: [String: [Option]]) {
            guard let json, let id = GovernanceScreens.text(json["id"]), let path = GovernanceScreens.text(json["path"]),
                  ServerRequests.isDocumentPath(path) || ServerRequests.sampleURL(path) != nil else { return nil }
            self.id = id
            self.path = path
            title = GovernanceScreens.text(json["title"]) ?? "Drawing"
            pin = json["pin"].flatMap { Action($0, lists: lists) }
            draw = json["draw"].flatMap { Action($0, lists: lists) }
            marks = (json["marks"]?.array ?? []).compactMap { m in
                guard let id = GovernanceScreens.text(m["id"]) else { return nil }
                let points: [Place] = (m["points"]?.array ?? []).compactMap { p in
                    guard let xy = p.array, xy.count == 2, let x = xy[0].number, let y = xy[1].number else { return nil }
                    return Place(x: x, y: y)
                }
                guard !points.isEmpty else { return nil }
                let words = [m["note"], m["about"], m["status"]].compactMap { GovernanceScreens.text($0) }.joined(separator: ", ")
                return Mark(id: id, page: Int(m["page"]?.number ?? 1), isPin: m["kind"]?.string == "pin", points: points,
                            words: words.isEmpty ? "A drawn mark" : words, tone: Tone(m["tone"]))
            }
        }

        /// The step with the new mark's place in it. A drawn line keeps no more points than it needs.
        public static func placed(_ action: Action, kind: String, points: [Place], page: Int) -> Action {
            var made = action.once()
            let step = max(1, Int((Double(points.count) / 200).rounded(.up)))
            let kept = points.enumerated().filter { $0.offset % step == 0 || $0.offset == points.count - 1 }.map(\.element)
            var args = action.args.object ?? [:]
            args["p_points"] = .array(kept.map { .array([.number(($0.x * 10000).rounded() / 10000), .number(($0.y * 10000).rounded() / 10000)]) })
            args["p_page"] = .number(Double(page))
            args["p_kind"] = .string(kind)
            made.args = .object(args)
            return made
        }
    }

    /// Attendance areas on a map (0480): each area's campus and corners, the campuses, and the step that draws a new one.
    /// The server hands over no student and no count here; the counts are in the sections, and small ones are not said.
    public struct AreaMap: Sendable, Equatable {
        public struct Spot: Sendable, Equatable {
            public var lat: Double
            public var lng: Double
            public init(lat: Double, lng: Double) {
                self.lat = lat
                self.lng = lng
            }
        }

        public struct Area: Sendable, Equatable, Identifiable {
            public var id: String
            public var name: String
            public var corners: [Spot]
            /// The same campus has the same color, one of five.
            public var color: Int
            /// Where the name goes: the middle of the area's own box.
            public var middle: Spot {
                let lats = corners.map(\.lat), lngs = corners.map(\.lng)
                return Spot(lat: ((lats.min() ?? 0) + (lats.max() ?? 0)) / 2, lng: ((lngs.min() ?? 0) + (lngs.max() ?? 0)) / 2)
            }
        }

        public struct Campus: Sendable, Equatable, Identifiable {
            public var id: String
            public var name: String
            public var spot: Spot
        }

        public var areas: [Area]
        public var campuses: [Campus]
        public var draw: Action?

        init?(_ json: JSONValue?, lists: [String: [Option]]) {
            guard let json, json.object != nil else { return nil }
            areas = (json["areas"]?.array ?? []).compactMap { a in
                guard let id = GovernanceScreens.text(a["id"]) else { return nil }
                let corners: [Spot] = (a["shape"]?.array ?? []).compactMap { AreaMap.spot($0) }
                guard corners.count >= 3 else { return nil }
                return Area(id: id, name: GovernanceScreens.plain(GovernanceScreens.text(a["name"]) ?? ""), corners: corners, color: Int(a["color"]?.number ?? 0))
            }
            campuses = (json["campuses"]?.array ?? []).compactMap { c in
                guard let id = GovernanceScreens.text(c["id"]), let lat = c["lat"]?.number, let lng = c["lng"]?.number, abs(lat) <= 90, abs(lng) <= 180 else { return nil }
                return Campus(id: id, name: GovernanceScreens.plain(GovernanceScreens.text(c["name"]) ?? ""), spot: Spot(lat: lat, lng: lng))
            }
            draw = json["draw"].flatMap { Action($0, lists: lists) }
            if areas.isEmpty && draw == nil { return nil }
        }

        static func spot(_ json: JSONValue) -> Spot? {
            guard let pair = json.array, pair.count >= 2, let lat = pair[0].number, let lng = pair[1].number, abs(lat) <= 90, abs(lng) <= 180 else { return nil }
            return Spot(lat: lat, lng: lng)
        }

        /// The step with the new area's corners in it, latitude first, the way the website keeps them.
        public static func outlined(_ action: Action, corners: [Spot]) -> Action {
            var made = action.once()
            var args = action.args.object ?? [:]
            args["p_shape"] = .array(corners.map { .array([.number(($0.lat * 1_000_000).rounded() / 1_000_000), .number(($0.lng * 1_000_000).rounded() / 1_000_000)]) })
            made.args = .object(args)
            return made
        }
    }

    /// The figures a screen draws, the same ones the website draws: bars or lines side by side, or work over time (0471).
    public struct Chart: Sendable, Equatable {
        public struct Series: Sendable, Equatable, Identifiable {
            public var name: String
            public var values: [Double?]
            /// Drawn lightly, such as a low and a high estimate.
            public var quiet: Bool
            public var id: String { name }
        }

        public struct Bar: Sendable, Equatable, Identifiable {
            public var index: Int
            public var label: String
            public var from: Date
            public var to: Date
            /// The day it was first set for.
            public var was: Date?
            /// How much is done, 0 to 1.
            public var done: Double
            public var isPoint: Bool
            public var tone: Tone
            public var id: Int { index }
        }

        public var title: String
        public var isMoney: Bool
        public var isBars: Bool
        public var x: [String]
        public var series: [Series]
        public var bars: [Bar]
        public var from: Date?
        public var to: Date?
        public var today: Date?

        init?(_ json: JSONValue?) {
            guard let json, json.object != nil else { return nil }
            title = GovernanceScreens.text(json["title"]) ?? ""
            isMoney = json["unit"]?.string == "money"
            isBars = json["kind"]?.string == "bar"
            x = (json["x"]?.array ?? []).map { $0.text ?? "" }
            series = (json["series"]?.array ?? []).compactMap { s in
                guard let name = GovernanceScreens.text(s["name"]) else { return nil }
                return Series(name: name, values: (s["values"]?.array ?? []).map(\.number), quiet: s["quiet"]?.bool ?? false)
            }
            from = Chart.day(json["from"])
            to = Chart.day(json["to"])
            today = Chart.day(json["today"])
            bars = (json["bars"]?.array ?? []).enumerated().compactMap { index, b in
                guard let label = GovernanceScreens.text(b["label"]), let end = Chart.day(b["to"]) else { return nil }
                return Bar(index: index, label: label, from: Chart.day(b["from"]) ?? end, to: end, was: Chart.day(b["was"]),
                           done: min(1, max(0, (b["done"]?.number ?? 0) / 100)), isPoint: b["point"]?.bool ?? false, tone: Tone(b["tone"]))
            }
            if json["kind"]?.string == "timeline" {
                guard !bars.isEmpty, from != nil, to != nil else { return nil }
            } else {
                guard !x.isEmpty, series.contains(where: { $0.values.contains { $0 != nil } }) else { return nil }
            }
        }

        public var isTimeline: Bool { !bars.isEmpty }

        /// Where a day stands between the first and the last, 0 to 1.
        public func place(_ day: Date) -> Double {
            guard let from, let to, to > from else { return 0 }
            return min(1, max(0, day.timeIntervalSince(from) / to.timeIntervalSince(from)))
        }

        static func day(_ json: JSONValue?) -> Date? {
            guard let words = json?.string else { return nil }
            let parts = words.prefix(10).split(separator: "-").compactMap { Int($0) }
            guard parts.count == 3 else { return nil }
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
            return calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))
        }
    }

    /// One screen's answer.
    public struct Screen: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var stack: String
        public var screen: String
        public var ref: String?
        public var title: String?
        public var intro: String?
        public var note: String?
        /// Closed-session records: never shown in a screenshot of the app switcher.
        public var isPrivate: Bool
        /// Said beside a sign-in with an emailed code, on a public page that shows more to the person it is about.
        public var signIn: String?
        public var empty: String?
        public var pick: Pick?
        public var search: Search?
        public var tiles: [Tile]
        public var actions: [Action]
        public var sections: [Section]
        public var drawing: Drawing?
        public var chart: Chart?
        public var map: AreaMap?
        /// Whether the phone keeps this answer to show without a signal.
        public var offline: Bool

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? false
            reason = GovernanceScreens.text(json["reason"])
            stack = json["stack"]?.string ?? ""
            screen = json["screen"]?.string ?? ""
            ref = GovernanceScreens.text(json["ref"])
            title = GovernanceScreens.text(json["title"])
            intro = GovernanceScreens.text(json["intro"])
            note = GovernanceScreens.text(json["note"])
            isPrivate = json["private"]?.bool ?? false
            signIn = GovernanceScreens.text(json["signin"])
            empty = GovernanceScreens.text(json["empty"])
            let lists: [String: [Option]] = (json["lists"]?.object ?? [:]).mapValues { Option.list($0) }
            if let p = json["pick"], p.object != nil {
                pick = Pick(label: GovernanceScreens.text(p["label"]) ?? "Show", ref: GovernanceScreens.text(p["ref"]),
                            none: GovernanceScreens.text(p["none"]), options: Option.list(p["options"]))
            } else {
                pick = nil
            }
            if let s = json["search"], s.object != nil {
                search = Search(prompt: GovernanceScreens.text(s["prompt"]) ?? "Search", q: GovernanceScreens.text(s["q"]))
            } else {
                search = nil
            }
            tiles = (json["tiles"]?.array ?? []).compactMap { t in
                guard let label = GovernanceScreens.text(t["label"]), let value = t["value"]?.text else { return nil }
                return Tile(label: label, value: GovernanceScreens.plain(value), detail: GovernanceScreens.text(t["detail"]).map(GovernanceScreens.plain),
                            tone: Tone(t["tone"]), open: Open(t["open"]))
            }
            actions = (json["actions"]?.array ?? []).compactMap { Action($0, lists: lists) }
            drawing = Drawing(json["drawing"], lists: lists)
            chart = Chart(json["chart"])
            map = AreaMap(json["map"], lists: lists)
            offline = json["offline"]?.bool ?? false
            sections = (json["sections"]?.array ?? []).enumerated().map { index, s in
                Section(index: index, title: GovernanceScreens.text(s["title"]).map(GovernanceScreens.plain) ?? "",
                        footer: GovernanceScreens.text(s["footer"]), empty: GovernanceScreens.text(s["empty"]),
                        text: GovernanceScreens.text(s["text"]),
                        rows: (s["rows"]?.array ?? []).compactMap { GovernanceScreens.row($0, lists: lists) },
                        actions: (s["actions"]?.array ?? []).compactMap { Action($0, lists: lists) }, read: s["read"]?.bool ?? false)
            }
        }
    }

    // MARK: Reading the server's answers

    static func text(_ json: JSONValue?) -> String? {
        let t = (json?.string ?? json?.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return t.isEmpty ? nil : t
    }

    /// Only an https address is opened, and only outside the app (the place a recording or a law is kept).
    static func safeLink(_ text: String) -> URL? {
        guard text.lowercased().hasPrefix("https://"), let url = URL(string: text), url.host != nil else { return nil }
        return url
    }

    static func row(_ json: JSONValue, lists: [String: [Option]]) -> Row? {
        guard let id = text(json["id"]), let title = text(json["title"]) else { return nil }
        let facts: [Fact] = (json["facts"]?.array ?? []).compactMap { pair in
            guard let items = pair.array, items.count == 2, let label = text(items[0]), let value = text(items[1]) else { return nil }
            return Fact(label: label, value: plain(value))
        }
        let lines: [Line] = (json["lines"]?.array ?? []).enumerated().compactMap { index, line in
            guard let title = text(line["title"]) else { return nil }
            return Line(index: index, title: plain(title), detail: text(line["detail"]).map(plain), value: text(line["value"]))
        }
        return Row(id: id, title: plain(title), detail: text(json["detail"]).map(plain), value: text(json["value"]),
                   status: text(json["status"]), tone: Tone(json["tone"]), facts: facts, lines: lines, body: text(json["body"]),
                   link: text(json["link"]).flatMap(safeLink), linkLabel: text(json["link_label"]) ?? "Open",
                   open: Open(json["open"]), actions: (json["actions"]?.array ?? []).compactMap { Action($0, lists: lists) }, files: RecordFile.list(json["files"]),
                   translate: OtherLanguage(json["translate"]))
    }

    /// A name as the website shows it, without the demo marker.
    public static func plain(_ text: String) -> String {
        text.replacingOccurrences(of: " (demo)", with: "").replacingOccurrences(of: " (synthetic)", with: "")
    }

    // MARK: Building a step's call

    public struct Problem: Error, Sendable, Equatable {
        public var words: String
        public init(_ words: String) { self.words = words }
    }

    /// The starting answers of a form: each field's own value; a required day starts on today.
    public static func values(_ fields: [Field], today: String) -> [String: String] {
        var out: [String: String] = [:]
        for f in fields {
            out[f.name] = f.value.isEmpty && f.required && f.kind == .date ? today : f.value
        }
        return out
    }

    /// The labels of the required fields that are asked and not answered yet.
    public static func missing(_ fields: [Field], _ values: [String: String]) -> [String] {
        fields.filter { $0.required && $0.asked(values) && blank(values[$0.name]) }.map(\.label)
    }

    static func blank(_ value: String?) -> Bool {
        (value ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// The call's arguments: the step's own, with each answer put where its field says.
    public static func arguments(_ action: Action, _ values: [String: String]) throws -> JSONValue {
        var args = action.args
        // "{new}" is a mark of this one attempt, so a step sent again after the phone was offline is done once.
        for (key, value) in args.object ?? [:] where value.string == "{new}" {
            set(&args, path: key, .string(UUID().uuidString.lowercased()))
        }
        for f in action.fields {
            let raw = f.asked(values) ? (values[f.name] ?? "").trimmingCharacters(in: .whitespacesAndNewlines) : ""
            let names = f.arg.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
            if raw.isEmpty {
                if ["flag", "push", "add"].contains(f.sendAs) || f.blank == "omit" { continue }
                let nothing: JSONValue = f.blank == "empty" ? .string("") : .null
                for name in names { set(&args, path: name, nothing) }
                continue
            }
            switch f.sendAs {
            case "number":
                guard let n = Double(raw.replacingOccurrences(of: ",", with: "").replacingOccurrences(of: "$", with: "")) else {
                    throw Problem("\(f.label): write a number.")
                }
                set(&args, path: f.arg, .number(n))
            case "int":
                guard let n = Int(raw) else { throw Problem("\(f.label): write a whole number.") }
                set(&args, path: f.arg, .number(Double(n)))
            case "bool":
                set(&args, path: f.arg, .bool(["true", "yes", "y"].contains(raw.lowercased())))
            case "list":
                let words = raw.split(whereSeparator: { $0 == "," || $0 == "\n" })
                    .map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
                set(&args, path: f.arg, .array(words.map { .string($0) }))
            case "seconds":
                guard let s = seconds(raw) else { throw Problem("\(f.label): write it as hours:minutes:seconds, such as 1:02:05.") }
                set(&args, path: f.arg, .number(Double(s)))
            case "flag":
                if ["yes", "true"].contains(raw.lowercased()), let item = f.item { append(&args, path: f.arg, item) }
            case "push":
                var item = f.item?.object ?? [:]
                item[f.key ?? "value"] = .string(raw)
                append(&args, path: f.arg, .object(item))
            case "add":
                append(&args, path: f.arg, .string(raw))
            case "pair":
                let parts = raw.split(separator: "|", maxSplits: 1, omittingEmptySubsequences: false).map(String.init)
                for (i, name) in names.enumerated() {
                    let part = i < parts.count ? parts[i].trimmingCharacters(in: .whitespaces) : ""
                    set(&args, path: name, part.isEmpty ? .null : .string(part))
                }
            default:
                set(&args, path: f.arg, .string(f.kind == .sha256 ? raw.lowercased() : raw))
            }
        }
        return args
    }

    /// The count's arguments: its own, with the answers it is taken with.
    public static func checkArguments(_ check: Check, _ values: [String: String]) -> JSONValue {
        var args = check.args
        for (name, field) in check.from {
            set(&args, path: name, opt(values[field]))
        }
        return args
    }

    static func set(_ json: inout JSONValue, path: String, _ value: JSONValue) {
        var keys = path.split(separator: ".").map(String.init)
        guard !keys.isEmpty else { return }
        let first = keys.removeFirst()
        var object = json.object ?? [:]
        if keys.isEmpty {
            object[first] = value
        } else {
            var inner = object[first] ?? .object([:])
            if inner.object == nil { inner = .object([:]) }
            set(&inner, path: keys.joined(separator: "."), value)
            object[first] = inner
        }
        json = .object(object)
    }

    static func append(_ json: inout JSONValue, path: String, _ value: JSONValue) {
        var list = lookup(json, path: path)?.array ?? []
        list.append(value)
        set(&json, path: path, .array(list))
    }

    static func lookup(_ json: JSONValue, path: String) -> JSONValue? {
        var current: JSONValue? = json
        for key in path.split(separator: ".") { current = current?[String(key)] }
        return current
    }

    /// "1:02:05", "62:05" or "3725" as seconds, or nil when it is not a time (app/captions.js seconds).
    public static func seconds(_ text: String) -> Int? {
        let t = text.trimmingCharacters(in: .whitespaces)
        if !t.isEmpty, t.allSatisfy(\.isNumber) { return Int(t) }
        let parts = t.split(separator: ":", omittingEmptySubsequences: false).map(String.init)
        guard parts.count == 2 || parts.count == 3, parts.allSatisfy({ !$0.isEmpty && $0.allSatisfy(\.isNumber) }),
              parts.last?.count == 2 else { return nil }
        let n = parts.compactMap { Int($0) }
        return parts.count == 3 ? n[0] * 3600 + n[1] * 60 + n[2] : n[0] * 60 + n[1]
    }

    /// 3725 -> "1:02:05", 65 -> "1:05".
    public static func clock(_ seconds: Double) -> String {
        let t = max(0, Int(seconds)), h = t / 3600, m = (t % 3600) / 60, s = t % 60
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, s) : String(format: "%d:%02d", m, s)
    }

    /// The words said after a step or before it: {key} is filled from the server's reply (a day in words), {=field}
    /// from the answer to a field (the label of the choice made).
    public static func fill(_ template: String, reply: JSONValue = .null, values: [String: String] = [:], fields: [Field] = []) -> String {
        var out = ""
        var rest = Substring(template)
        while let open = rest.firstIndex(of: "{") {
            out += rest[..<open]
            guard let close = rest[open...].firstIndex(of: "}") else { out += rest[open...]; return clean(out) }
            let key = String(rest[rest.index(after: open)..<close])
            if key.hasPrefix("=") {
                let name = String(key.dropFirst())
                let answer = (values[name] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                let label = fields.first(where: { $0.name == name })?.options.first(where: { $0.value == answer })?.label
                out += label ?? answer
            } else {
                out += words(reply[key])
            }
            rest = rest[rest.index(after: close)...]
        }
        out += rest
        return clean(out)
    }

    static func clean(_ text: String) -> String {
        var t = text
        while t.contains("  ") { t = t.replacingOccurrences(of: "  ", with: " ") }
        return t.replacingOccurrences(of: " :", with: ":").replacingOccurrences(of: " .", with: ".").trimmingCharacters(in: .whitespaces)
    }

    /// A value from the server as words: a day as "Dec 31, 2026", a whole number without a decimal point.
    public static func words(_ json: JSONValue?) -> String {
        guard let json else { return "" }
        if let s = json.string, s.count == 10, let d = SafetyScreens.date(day: s) {
            let f = DateFormatter()
            f.locale = Locale(identifier: "en_US")
            f.dateFormat = "MMM d, yyyy"
            return f.string(from: d)
        }
        return json.text ?? ""
    }

    /// What to say once a step went through: the step's own words, filled from the reply.
    public static func doneWords(_ action: Action, reply: JSONValue) -> String {
        let first = fill(action.done, reply: reply)
        if first.isEmpty, let other = action.doneElse { return fill(other, reply: reply) }
        return first.isEmpty ? "Done." : first
    }

    /// The server's refusal, in its own words, or nil when the step went through.
    public static func refusal(_ reply: JSONValue) -> String? {
        if reply["allowed"]?.bool == false { return text(reply["reason"]) ?? "K12 Stack did not take it." }
        return nil
    }
}

// MARK: - Captions

/// A caption file read on the phone into timed captions (app/captions.js parseCaptions): WebVTT, SubRip, or a plain
/// list of timestamps and lines. This only reads: the server decides what is kept, and leaves out whatever falls inside
/// a closed session.
public enum Captions {
    public struct Cue: Sendable, Equatable {
        public var start: Double
        public var end: Double
        public var speaker: String?
        public var text: String

        public var json: JSONValue {
            .object(["start": .number(start), "end": .number(end), "speaker": speaker.map { .string($0) } ?? .null, "text": .string(text)])
        }
    }

    public struct Parsed: Sendable, Equatable {
        public var format: String?
        public var cues: [Cue]
        public var skipped: Int
    }

    static let time = #"(?:(\d{1,3}):)?(\d{1,2}):(\d{2})(?:[.,](\d{1,3}))?"#
    static var arrow: NSRegularExpression { regex(#"^\s*"# + time + #"\s*-->\s*"# + time + #"(?:\s+.*)?$"#) }
    static var stamp: NSRegularExpression { regex(#"^\s*\[?"# + time + #"\]?\s+(.+)$"#) }
    static var voice: NSRegularExpression { regex(#"<v(?:\.[^\s>]*)?\s+([^>]+)>"#) }
    static var tag: NSRegularExpression { regex(#"<[^>]*>"#) }
    static var named: NSRegularExpression { regex(#"^([A-Z][\w .'-]{0,40}):\s+(.+)$"#) }

    static func regex(_ pattern: String) -> NSRegularExpression {
        // The patterns above are fixed and valid.
        try! NSRegularExpression(pattern: pattern)
    }

    static func groups(_ regex: NSRegularExpression, _ text: String) -> [String?]? {
        let ns = text as NSString
        guard let m = regex.firstMatch(in: text, range: NSRange(location: 0, length: ns.length)) else { return nil }
        return (0..<m.numberOfRanges).map { i in
            let r = m.range(at: i)
            return r.location == NSNotFound ? nil : ns.substring(with: r)
        }
    }

    static func secs(_ h: String?, _ m: String?, _ s: String?, _ ms: String?) -> Double {
        let frac: Double
        if let ms, !ms.isEmpty {
            let padded = ms.count >= 3 ? String(ms.prefix(3)) : ms + String(repeating: "0", count: 3 - ms.count)
            frac = Double(padded).map { $0 / 1000 } ?? 0
        } else {
            frac = 0
        }
        return Double(Int(h ?? "") ?? 0) * 3600 + Double(Int(m ?? "") ?? 0) * 60 + Double(Int(s ?? "") ?? 0) + frac
    }

    static func clean(_ text: String) -> String {
        let ns = text as NSString
        var t = tag.stringByReplacingMatches(in: text, range: NSRange(location: 0, length: ns.length), withTemplate: "")
        for (from, to) in [("&amp;", "&"), ("&lt;", "<"), ("&gt;", ">"), ("&nbsp;", " "), ("&quot;", "\""), ("&#39;", "'")] {
            t = t.replacingOccurrences(of: from, with: to)
        }
        return t.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    public static func parse(_ raw: String) -> Parsed {
        var text = raw.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n")
        if text.hasPrefix("\u{FEFF}") { text.removeFirst() }
        text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return Parsed(format: nil, cues: [], skipped: 0) }
        let vtt = text.hasPrefix("WEBVTT")
        var blocks: [String] = []
        var current: [String] = []
        var blankRun = 0
        for line in text.components(separatedBy: "\n") {
            if line.isEmpty {
                blankRun += 1
                if blankRun == 1 && !current.isEmpty { blocks.append(current.joined(separator: "\n")); current = [] }
            } else {
                blankRun = 0
                current.append(line)
            }
        }
        if !current.isEmpty { blocks.append(current.joined(separator: "\n")) }
        var cues: [Cue] = []
        var skipped = 0
        var comma = false
        for block in blocks {
            let lines = block.components(separatedBy: "\n")
            guard let at = lines.firstIndex(where: { groups(arrow, $0) != nil }), let g = groups(arrow, lines[at]) else { skipped += 1; continue }
            if lines[at].contains(",") { comma = true }
            let body = lines[(at + 1)...].joined(separator: "\n")
            var speaker: String?
            if let v = groups(voice, body), v.count > 1, let name = v[1] {
                let said = clean(name)
                speaker = said.isEmpty ? nil : said
            }
            cues.append(Cue(start: secs(g[1], g[2], g[3], g[4]), end: secs(g[5], g[6], g[7], g[8]), speaker: speaker, text: clean(body)))
        }
        if !cues.isEmpty { return Parsed(format: vtt ? "WebVTT" : comma ? "SubRip" : "Timed text", cues: cues, skipped: skipped) }

        // A plain list: "[00:12:05] Name: text" or "00:12:05 text". A caption ends where the next one starts.
        var found: [(start: Double, line: String)] = []
        for line in text.components(separatedBy: "\n") where !line.trimmingCharacters(in: .whitespaces).isEmpty {
            if let g = groups(stamp, line), let words = g[5] {
                found.append((secs(g[1], g[2], g[3], g[4]), words))
            } else if !found.isEmpty {
                found[found.count - 1].line += " " + line.trimmingCharacters(in: .whitespaces)
            }
        }
        guard !found.isEmpty else { return Parsed(format: nil, cues: [], skipped: blocks.count) }
        let out: [Cue] = found.enumerated().map { i, f in
            let next = i + 1 < found.count ? max(f.start, found[i + 1].start) : f.start + 5
            if let g = groups(named, f.line), let who = g[1], let said = g[2] {
                return Cue(start: f.start, end: next, speaker: who.trimmingCharacters(in: .whitespaces), text: clean(said))
            }
            return Cue(start: f.start, end: next, speaker: nil, text: clean(f.line))
        }
        return Parsed(format: "Timed text", cues: out, skipped: 0)
    }

    /// What load_transcript is given: the captions and their format.
    public static func args(_ parsed: Parsed) -> [String: JSONValue] {
        ["p_cues": .array(parsed.cues.map(\.json)), "p_format": parsed.format.map { .string($0) } ?? .null]
    }
}
