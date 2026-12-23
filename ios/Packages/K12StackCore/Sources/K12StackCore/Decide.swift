import Foundation

/// The one way a to-do is decided on the phone: the stack's own checks (the card from my_work_review), what they
/// recommend, and Approve, Hold or Decline. Each choice runs the stack's own server function, which checks the
/// person's role, limit and separation of duties again; the phone holds no rule. Where an area has no step for a
/// choice, the choice says so instead of pretending.
public struct Decision: Sendable, Equatable {
    public enum Choice: String, Sendable, CaseIterable {
        case approve, hold, decline
    }

    public struct Option: Sendable, Equatable, Identifiable {
        public var choice: Choice
        public var label: String
        /// What the choice does, in one sentence. Shown on the card and in the confirmation.
        public var effect: String
        /// A reason is needed, because whoever asked will read it.
        public var needsReason: Bool
        /// The stack's own function. Nil: the choice changes nothing on the server (a hold that leaves it waiting).
        public var call: ServerCall?
        /// A department's money approval (0273): the phone asks for Face ID and the district checks the signature
        /// before the stack's own function runs, as the person (approval_challenge, the payment-release service).
        public var faceID: Bool
        public var id: Choice { choice }

        public init(choice: Choice, label: String, effect: String, needsReason: Bool = false, call: ServerCall?, faceID: Bool = false) {
            self.choice = choice
            self.label = label
            self.effect = effect
            self.needsReason = needsReason
            self.call = call
            self.faceID = faceID
        }
    }

    public var options: [Option]
    public var recommended: Choice
    /// Said on the card when an area has no step for one of the three choices.
    public var note: String?

    public func option(_ choice: Choice) -> Option? { options.first { $0.choice == choice } }

    /// What the phone can decide for this to-do, or nil when it opens its own screen or is finished on the web.
    /// `recommend` is the stack's own pick ("approve", "hold" or "decline") when it gives one.
    public static func make(for item: WorkItem, tone: String?, recommend: String?) -> Decision? {
        let options: [Option]
        var note: String?
        switch (item.source, kind(item)) {
        case ("people.absences", _):
            options = [
                Option(choice: .approve, label: "Approve", effect: "Approves the leave. Human Resource's leave rules are checked again first.",
                       call: .approve_absence),
                Option(choice: .hold, label: "Hold", effect: "Leaves it waiting on your list. Nothing is sent to the employee.", call: nil),
                Option(choice: .decline, label: "Deny", effect: "Denies the leave. The employee sees your reason.",
                       needsReason: true, call: .deny_absence),
            ]
            note = "Human Resource has no hold step, so Hold only keeps it on your list."
        case ("finance.needs_me", "Approve a requisition"):
            options = [
                Option(choice: .approve, label: "Approve",
                       effect: "Issues the purchase order, once Face ID confirms it's you. Finance's contract, procurement and budget checks run again first.",
                       call: .approve_requisition, faceID: true),
                Option(choice: .hold, label: "Hold",
                       effect: "Sends it back to the requester with your reason, so they can change it and send it again. It isn't denied.",
                       needsReason: true, call: .decide_requisition),
                Option(choice: .decline, label: "Decline", effect: "Denies the requisition. The requester sees your reason.",
                       needsReason: true, call: .decide_requisition),
            ]
        case ("technology.requisitions", _):
            // The IT Director's approval of a department purchase (Technology 0025, 0298). approve_department_requisition
            // checks again that this person may, within their limit, and that they didn't ask for it; going against a
            // "don't approve" needs a note. Approving moves the department's money toward Finance, so it takes Face ID.
            options = [
                Option(choice: .approve, label: "Approve",
                       effect: "Approves it for the department, once Face ID confirms it's you. Finance then checks it against contracts and procurement law before a purchase order is issued.",
                       call: .approve_department_requisition, faceID: true),
                Option(choice: .hold, label: "Hold", effect: "Leaves it waiting on your list. Nothing is sent to whoever asked.", call: nil),
                Option(choice: .decline, label: "Return",
                       effect: "Returns it to whoever asked, with your reason. It isn't ordered.",
                       needsReason: true, call: .return_department_requisition),
            ]
            note = "The department has no hold step for a purchase, so Hold only keeps it on your list."
        case ("capital.pay_apps", "Certify"):
            // A construction manager certifying that the work billed is in place (Capital 0010). The stack checks
            // again that this person may, and that they did not enter it.
            options = [
                Option(choice: .approve, label: "Certify",
                       effect: "Certifies the pay application, once Face ID confirms it's you. It goes to the construction director to approve.",
                       call: .certify_pay_app, faceID: true),
                Option(choice: .hold, label: "Hold", effect: "Leaves it waiting on your list. Nothing is sent to anyone.", call: nil),
                Option(choice: .decline, label: "Return",
                       effect: "Sends it back to the project manager with your reason, to fix with the contractor and enter again.",
                       needsReason: true, call: .return_pay_app),
            ]
        case ("capital.pay_apps", "Approve"):
            options = [
                Option(choice: .approve, label: "Approve",
                       effect: "Approves the pay application, once Face ID confirms it's you. It becomes an invoice for Accounts Payable to pay.",
                       call: .approve_pay_app, faceID: true),
                Option(choice: .hold, label: "Hold", effect: "Leaves it waiting on your list. Nothing is sent to anyone.", call: nil),
                Option(choice: .decline, label: "Return",
                       effect: "Sends it back to the project manager with your reason, to fix with the contractor and enter again.",
                       needsReason: true, call: .return_pay_app),
            ]
        case ("finance.expense_reports", _):
            // A staff member's month of mileage (or other travel) that reached their supervisor (Core 0232). Finance's
            // decide_expense_report checks again that this person may approve it.
            options = [
                Option(choice: .approve, label: "Approve",
                       effect: "Approves the reimbursement, once Face ID confirms it's you. It goes to Accounts Payable for the next payment run.",
                       call: .decide_expense_report, faceID: true),
                Option(choice: .hold, label: "Hold", effect: "Leaves it waiting on your list. Nothing is sent to the employee.", call: nil),
                Option(choice: .decline, label: "Return",
                       effect: "Sends it back to the employee with your reason, so they can fix it and send it again.",
                       needsReason: true, call: .decide_expense_report),
            ]
        case ("transportation.trips", "tr-trip") where FieldTrip.step(fromKey: item.key) == "approve":
            // A field or extracurricular trip waiting on its approver (Transportation 0245). tr_decide_trip checks
            // again that this person may decide it, that they didn't ask for it, and that nothing on its check card
            // stops it. Approving records the trip's estimated cost, and the trip goes to Transportation to schedule.
            options = [
                Option(choice: .approve, label: "Approve",
                       effect: "Approves the trip and records its estimated cost, once Face ID confirms it's you. Transportation then schedules the bus and driver.",
                       call: .tr_decide_trip, faceID: true),
                Option(choice: .hold, label: "Hold", effect: "Leaves it waiting on your list. Nothing is sent to whoever asked.", call: nil),
                Option(choice: .decline, label: "Deny", effect: "Denies the trip. Whoever asked sees your reason with it.",
                       needsReason: true, call: .tr_decide_trip),
            ]
            note = "Transportation has no hold step for a trip, so Hold only keeps it on your list."
        case ("planning.approve", _):
            // A campus or district improvement plan submitted for approval (Planning 0214). pf_decide_plan checks again
            // that this person may, that they didn't submit it, and that nothing the plan needs is missing.
            options = [
                Option(choice: .approve, label: "Approve",
                       effect: "Approves the plan. Its content is sealed, and whoever submitted it is told.",
                       call: .pf_decide_plan),
                Option(choice: .hold, label: "Hold", effect: "Leaves it waiting on your list. Nothing is sent to whoever submitted it.", call: nil),
                Option(choice: .decline, label: "Return",
                       effect: "Sends it back with your reason, so whoever submitted it can change it and submit it again.",
                       needsReason: true, call: .pf_decide_plan),
            ]
            note = "Planning has no hold step for a plan, so Hold only keeps it on your list."
        case ("planning.action", _):
            // An action step of a plan's strategy, assigned to this person (Planning 0214).
            options = [
                Option(choice: .approve, label: "Mark it done",
                       effect: "Marks the step done, with your note on how it went if you add one. The plan shows it.",
                       call: .pf_complete_action),
                Option(choice: .hold, label: "Not yet", effect: "Leaves it on your list. Nothing changes on the plan.", call: nil),
            ]
            note = "To change or drop the step, ask whoever leads the plan."
        case ("federal_programs.review", _):
            // Documentation a campus submitted for a federal requirement (Federal Programs 0221). fp_review checks again
            // that this person reviews it and that they didn't submit it.
            options = [
                Option(choice: .approve, label: "Accept",
                       effect: "Accepts the documentation. The requirement is met, and whoever submitted it is told.",
                       call: .fp_review),
                Option(choice: .hold, label: "Under review",
                       effect: "Marks it under review, so whoever submitted it sees that you have it.",
                       call: .fp_review),
                Option(choice: .decline, label: "Return",
                       effect: "Sends it back with what is missing, so the campus can file it and submit it again.",
                       needsReason: true, call: .fp_review),
            ]
        case ("governance.owned", "directive"):
            // A Board directive this person owns (Governance 0167). save_directive checks again that this person may
            // close it; Board Services closes it otherwise.
            options = [
                Option(choice: .approve, label: "Mark it done",
                       effect: "Closes the directive as done, with your note on how it was completed.",
                       needsReason: true, call: .save_directive),
                Option(choice: .hold, label: "Hold", effect: "Keeps it open on your list. Nothing changes.", call: nil),
                Option(choice: .decline, label: "Drop it",
                       effect: "Closes the directive as dropped, with your reason.",
                       needsReason: true, call: .save_directive),
            ]
        case ("governance.owned", "priority"):
            options = [
                Option(choice: .approve, label: "Mark it done",
                       effect: "Marks the priority done, with your note.",
                       needsReason: true, call: .save_priority),
                Option(choice: .hold, label: "Keep it going", effect: "Keeps it active on your list. Nothing changes.", call: nil),
                Option(choice: .decline, label: "Drop it",
                       effect: "Marks the priority dropped, with your reason.",
                       needsReason: true, call: .save_priority),
            ]
        case ("people.timesheet_sign", "timesheet"):
            // The person's own week (HR 0020, 0299). Signing is theirs alone: submit_timesheet runs as them, only after
            // Face ID is checked by the district. Thomas, Dec 22: "If a signature is needed it shows up in the task list
            // and you can sign with face ID."
            options = [
                Option(choice: .approve, label: "Sign",
                       effect: "Signs your week, once Face ID confirms it's you, and sends it to your supervisor to approve.",
                       call: .submit_timesheet, faceID: true),
                Option(choice: .hold, label: "Not yet", effect: "Leaves it on your list. Nothing is sent.", call: nil),
            ]
        case ("people.timesheets", "approve"):
            // A week of someone this person supervises (HR 0020, 0323). approve_timesheet checks again that they may, that
            // every clock-in has its clock-out, and that another job's supervisor has confirmed that job's hours.
            options = [
                Option(choice: .approve, label: "Approve",
                       effect: "Approves the week, once Face ID confirms it's you. Payroll pays these hours on the next run.",
                       call: .approve_timesheet, faceID: true),
                Option(choice: .hold, label: "Hold", effect: "Leaves it waiting on your list. Nothing is sent to the employee.", call: nil),
                Option(choice: .decline, label: "Return", effect: "Sends the week back to the employee with your reason.",
                       needsReason: true, call: .return_timesheet),
            ]
        case ("people.timesheets", "job"):
            // The hours of a second job this person runs (0320). Their own supervisor approves the week afterwards.
            options = [
                Option(choice: .approve, label: "Confirm",
                       effect: "Confirms this job's hours, once Face ID confirms it's you. Their own supervisor approves the week next.",
                       call: .confirm_job_hours, faceID: true),
                Option(choice: .hold, label: "Not yet", effect: "Leaves it on your list. Nothing is sent.", call: nil),
            ]
            note = "If the hours are wrong, add or fix the punch on My team first."
        case ("people.extra_duty", "decide"):
            // Extra duty or a second job, before the work starts (0322). decide_extra_duty checks again that this person
            // may, that they didn't ask for it, and that the budget has room.
            options = [
                Option(choice: .approve, label: "Approve",
                       effect: "Approves the work, once Face ID confirms it's you. They can start on its first day.",
                       call: .decide_extra_duty, faceID: true),
                Option(choice: .hold, label: "Hold", effect: "Leaves it waiting on your list. Nothing is sent to whoever asked.", call: nil),
                Option(choice: .decline, label: "Say no", effect: "Tells whoever asked that it isn't approved, with your reason.",
                       needsReason: true, call: .decide_extra_duty),
            ]
        case ("people.grant_time_sign", "sign"):
            // The person's own record of how a grant paid for their time (0322). Changing the percents first is on My HR.
            options = [
                Option(choice: .approve, label: "Sign",
                       effect: "Signs the record as it stands, once Face ID confirms it's you: \"\(TimeScreens.GrantRecord.statement)\" Your supervisor confirms it next.",
                       call: .sign_grant_time, faceID: true),
                Option(choice: .hold, label: "Not yet", effect: "Leaves it on your list. Nothing is sent.", call: nil),
            ]
            note = "To change the percents before you sign, open it on My HR."
        case ("people.grant_time_confirm", "confirm"):
            options = [
                Option(choice: .approve, label: "Confirm",
                       effect: "Confirms the record matches the work, once Face ID confirms it's you.",
                       call: .confirm_grant_time, faceID: true),
                Option(choice: .hold, label: "Not yet", effect: "Leaves it on your list. Nothing is sent.", call: nil),
                Option(choice: .decline, label: "Return", effect: "Sends it back to the employee with what doesn't match.",
                       needsReason: true, call: .confirm_grant_time),
            ]
        case ("learning.agreements", "agreement"):
            // A supplemental agreement offered to the teacher (TEC 21.4045, Learning 0079, 0299). Only the teacher signs
            // it, and may decline: declining takes no Face ID.
            options = [
                Option(choice: .approve, label: "Sign",
                       effect: "Signs the agreement, once Face ID confirms it's you. Your name and how you signed are kept with it.",
                       call: .respond_supplemental_agreement, faceID: true),
                Option(choice: .hold, label: "Not yet", effect: "Leaves it on your list. Nothing is sent.", call: nil),
                Option(choice: .decline, label: "Decline", effect: "Declines the agreement. Whoever offered it is told.",
                       call: .respond_supplemental_agreement),
            ]
        default:
            return nil
        }
        return Decision(options: options, recommended: pick(tone: tone, recommend: recommend, options: options), note: note)
    }

    /// The stack's own pick when it gives one the area offers; otherwise the checks decide: all passed, approve;
    /// something to look at, hold; something stopped it, decline when the area can, or hold.
    public static func pick(tone: String?, recommend: String?, options: [Option]) -> Choice {
        let offered = Set(options.map(\.choice))
        if let recommend, let choice = Choice(rawValue: recommend), offered.contains(choice) { return choice }
        switch tone {
        case "ok": return .approve
        case "bad": return offered.contains(.decline) ? .decline : .hold
        default: return .hold
        }
    }

    /// The to-do's kind, for keys the stack writes as "Kind:id" (finance.needs_me).
    public static func kind(_ item: WorkItem) -> String {
        guard let colon = item.key.firstIndex(of: ":") else { return "" }
        return String(item.key[..<colon])
    }

    /// The record the to-do is about: the part after "Kind:", or the whole key.
    public static func record(_ item: WorkItem) -> String {
        guard let colon = item.key.firstIndex(of: ":") else { return item.key }
        return String(item.key[item.key.index(after: colon)...])
    }

    /// The arguments for the option's server function. Nil when the option calls nothing.
    public static func args(_ option: Option, item: WorkItem, reason: String) -> JSONValue? {
        let reason = reason.trimmingCharacters(in: .whitespacesAndNewlines)
        let id = JSONValue.string(record(item))
        switch option.call {
        case .approve_absence:
            var args: [String: JSONValue] = ["p_id": id]
            if !reason.isEmpty { args["p_note"] = .string(reason) }
            return .object(args)
        case .deny_absence:
            return .object(["p_id": id, "p_note": .string(reason)])
        case .approve_requisition:
            return .object(["p_req": id])
        case .decide_requisition:
            return .object(["p_req": id, "p_decision": .string(option.choice == .hold ? "Returned" : "Denied"), "p_reason": .string(reason)])
        case .approve_invoice:
            return .object(["p_invoice": id])
        case .approve_department_requisition:
            var args: [String: JSONValue] = ["p_req": id]
            if !reason.isEmpty { args["p_note"] = .string(reason) }
            return .object(args)
        case .return_department_requisition:
            return .object(["p_req": id, "p_reason": .string(reason)])
        case .certify_pay_app, .approve_pay_app:
            return .object(["p_id": id])
        case .return_pay_app:
            return .object(["p_id": id, "p_reason": .string(reason)])
        case .enter_inbox_invoice:
            return .object(["p_id": id])
        case .return_inbox_invoice:
            return .object(["p_id": id, "p_reason": .string(reason)])
        case .tr_decide_trip:
            guard let trip = FieldTrip.id(fromKey: item.key) else { return nil }
            var args: [String: JSONValue] = ["p_id": .string(trip), "p_approve": .bool(option.choice == .approve)]
            if !reason.isEmpty { args["p_note"] = .string(reason) }
            return .object(args)
        case .decide_budget_transfer:
            var args: [String: JSONValue] = ["p_id": id, "p_approve": .bool(option.choice == .approve)]
            if !reason.isEmpty { args["p_note"] = .string(reason) }
            return .object(args)
        case .post_journal_entry:
            return .object(["p_entry": id])
        case .create_payment_run:
            return .object([:])
        case .decide_expense_report:
            var args: [String: JSONValue] = ["p_report": id, "p_approve": .bool(option.choice == .approve)]
            if !reason.isEmpty { args["p_note"] = .string(reason) }
            return .object(args)
        case .pf_decide_plan:
            var args: [String: JSONValue] = ["p_id": id, "p_approve": .bool(option.choice == .approve)]
            if !reason.isEmpty { args["p_reason"] = .string(reason) }
            return .object(args)
        case .pf_complete_action:
            var args: [String: JSONValue] = ["p_id": id]
            if !reason.isEmpty { args["p_note"] = .string(reason) }
            return .object(args)
        case .fp_review:
            let accept: JSONValue = option.choice == .approve ? .bool(true) : option.choice == .decline ? .bool(false) : .null
            var args: [String: JSONValue] = ["p_requirement": id, "p_accept": accept]
            if !reason.isEmpty { args["p_note"] = .string(reason) }
            return .object(args)
        case .save_directive, .save_priority:
            return .object(["p_id": id, "p_fields": GovernanceItem.fields(option, reason: reason)])
        case .submit_timesheet:
            return .object(["p_week": id])
        case .respond_supplemental_agreement:
            return .object(["p_id": id, "p_accept": .bool(option.choice == .approve)])
        case .approve_timesheet:
            return .object(["p_id": id])
        case .return_timesheet:
            return .object(["p_id": id, "p_note": .string(reason)])
        case .confirm_job_hours:
            // "job:<timesheet>:<job>"
            let parts = item.key.split(separator: ":").map(String.init)
            guard parts.count == 3 else { return nil }
            return .object(["p_timesheet": .string(parts[1]), "p_job": .string(parts[2])])
        case .decide_extra_duty:
            return .object(["p_id": id, "p_approve": .bool(option.choice == .approve), "p_note": reason.isEmpty ? .null : .string(reason)])
        case .sign_grant_time:
            return .object(["p_id": id])
        case .confirm_grant_time:
            return .object(["p_id": id, "p_ok": .bool(option.choice == .approve), "p_note": reason.isEmpty ? .null : .string(reason)])
        default:
            return nil
        }
    }

    /// Said once the choice is done.
    public static func done(_ option: Option) -> String {
        switch (option.choice, option.call) {
        case (.approve, .some(.pf_decide_plan)): return "Approved. The plan is sealed, and whoever submitted it is told."
        case (.decline, .some(.pf_decide_plan)): return "Returned with your reason. Whoever submitted it is told."
        case (.approve, .some(.pf_complete_action)): return "Marked done. The plan shows it."
        case (.approve, .some(.fp_review)): return "Accepted. Whoever submitted it is told."
        case (.hold, .some(.fp_review)): return "Marked under review. Whoever submitted it sees that you have it."
        case (.decline, .some(.fp_review)): return "Returned with what is missing. The campus is told."
        case (.approve, .some(.save_directive)), (.approve, .some(.save_priority)): return "Marked done, with your note."
        case (.decline, .some(.save_directive)), (.decline, .some(.save_priority)): return "Dropped, with your reason."
        case (.hold, nil) where option.label == "Not yet": return "Not yet. It stays on your list."
        case (.approve, .some(.certify_pay_app)): return "Certified. It goes to the construction director next."
        case (.approve, .some(.approve_pay_app)): return "Approved. Accounts Payable pays it next."
        case (.approve, .some(.enter_inbox_invoice)): return "Entered. Whoever sent it is told where it stands."
        case (.approve, .some(.tr_decide_trip)): return "Approved. It goes to Transportation to schedule."
        case (.decline, .some(.tr_decide_trip)): return "Denied, with your reason. Whoever asked sees it."
        case (.approve, .some(.post_journal_entry)): return "Posted to the books."
        case (.approve, .some(.create_payment_run)): return "Built a draft payment run. It waits for someone to release it with Face ID."
        case (.approve, .some(.approve_department_requisition)): return "Approved for the department. It goes to Finance next."
        case (.approve, .some(.submit_timesheet)): return "Signed and sent to your supervisor."
        case (.approve, .some(.respond_supplemental_agreement)): return "Signed. The agreement is in effect."
        case (.approve, .some(.approve_timesheet)): return "Approved. Payroll was told."
        case (.decline, .some(.return_timesheet)): return "Sent back to them with your reason."
        case (.approve, .some(.confirm_job_hours)): return "Confirmed. Their own supervisor approves the week next."
        case (.approve, .some(.decide_extra_duty)): return "Approved. They were told."
        case (.decline, .some(.decide_extra_duty)): return "Not approved. They were told why."
        case (.approve, .some(.sign_grant_time)): return "Signed. Your supervisor confirms it next."
        case (.approve, .some(.confirm_grant_time)): return "Confirmed."
        case (.decline, .some(.confirm_grant_time)): return "Sent back to them with your reason."
        case (.decline, .some(.respond_supplemental_agreement)): return "Declined. Whoever offered it is told."
        case (.approve, _): return "Approved."
        case (.decline, .some(.return_pay_app)): return "Sent back to the project manager with your reason."
        case (.decline, .some(.return_inbox_invoice)): return "Sent back to whoever sent it, with your reason."
        case (.decline, .some(.return_department_requisition)): return "Returned to whoever asked, with your reason."
        case (.hold, nil): return "Held. It stays on your list."
        case (.hold, _): return "Sent back to the requester with your reason."
        case (.decline, _):
            switch option.label {
            case "Deny": return "Denied, with your reason."
            case "Return": return "Sent back to the employee with your reason."
            default: return "Declined, with your reason."
            }
        }
    }
}
