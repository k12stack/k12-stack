import Foundation

/// The places in the app a sentence can take a person. Words are tried first, as everywhere else in the app;
/// Apple Intelligence on the phone is asked only when the words place nothing, and it can only pick one of these.
public enum Destination: String, CaseIterable, Sendable {
    case workOrders
    case nextWorkOrder
    case directions
    case waiting
    case mileage
    case settings

    /// What the place is, for the screen and for the model that picks one.
    public var summary: String {
        switch self {
        case .workOrders: return "the list of work orders assigned to me"
        case .nextWorkOrder: return "the next work order I should do, with its walk-through"
        case .directions: return "directions to the campus of my next work order"
        case .waiting: return "the things waiting on me to review or decide"
        case .mileage: return "my tracked mileage, the days to approve and my mileage report"
        case .settings: return "the app's settings"
        }
    }

    public var opening: String {
        switch self {
        case .workOrders: return "Here are your work orders."
        case .nextWorkOrder: return "Here is your next work order."
        case .directions: return "Opening directions to your next work order."
        case .waiting: return "Here is what is waiting on you."
        case .mileage: return "Here is your mileage."
        case .settings: return "Here are the settings."
        }
    }

    /// The place a sentence asks for by its words, or nil. A sentence that asks for something to be done
    /// ("it is cold in my room") is never placed here: it goes to the stacks' own offers.
    public static func match(_ text: String) -> Destination? {
        let said = text.lowercased()
        let orders = "(work ?orders?|jobs?|wo|tickets? for (me|maintenance))"
        if Pattern.test("\\b(directions?|navigate|drive me|route|how do i get|show me the way|in maps)\\b", said)
            || Pattern.test("\\b(take|get) me (to|there)\\b", said) && Pattern.test("\\b(there|campus|next|job|work ?order)\\b", said)
            && !Pattern.test("\\b(work ?orders|jobs)\\s*\\??$", said) {
            return .directions
        }
        if Pattern.test("\\bnext\\s+(\(orders)|work|thing to fix|stop)\\b", said)
            || Pattern.test("\\bwhat('?s| is) (my )?next\\b", said)
            || Pattern.test("\\b(close|finish|walk me through)\\b.*\\b\(orders)\\b", said) {
            return .nextWorkOrder
        }
        if Pattern.test("^(show|open|see|list|go to|take me to|bring up|what are)?\\s*(me\\s+)?(all\\s+)?(of\\s+)?my\\s+\(orders)\\s*\\??$", said)
            || Pattern.test("^(show|open|list|go to)\\s+(me\\s+)?(the\\s+)?\(orders)\\b", said)
            || Pattern.test("\\bhow many \(orders)\\b", said) {
            return .workOrders
        }
        if Pattern.test("\\b(waiting on me|my to-?dos?|my inbox|needs? my (approval|review|decision)|what do i (need|have) to (approve|do))\\b", said) {
            return .waiting
        }
        if Pattern.test("\\b(mileage|my miles|miles (i|did i|have i) (drove|drive|driven))\\b", said) {
            return .mileage
        }
        if Pattern.test("^(open |show |go to )?(the )?settings\\s*\\??$", said) {
            return .settings
        }
        return nil
    }

    /// The model's answer, read back into a place. Anything else is no place.
    public static func fromModel(_ answer: String) -> Destination? {
        let trimmed = answer.trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
        return allCases.first { $0.rawValue.lowercased() == trimmed.lowercased() }
    }

    /// What Apple Intelligence is told when it picks a place. It sees the sentence and the list, nothing else.
    public static var modelInstructions: String {
        var lines = [
            "You route a school district employee's sentence to one place in the K12 Stack phone app.",
            "Answer with exactly one name from the list, or none when no place fits.",
            "Never invent a place. Never answer the sentence itself.",
        ]
        for place in allCases { lines.append("\(place.rawValue): \(place.summary)") }
        lines.append("none: no place fits")
        return lines.joined(separator: "\n")
    }
}

/// Apple Intelligence on the phone. The district decides whether it may be used (ai_check, the same check the web
/// App's on-device model asks); the sentence and the work order never leave the phone for it.
public enum OnDeviceAI {
    public static let vendor = "Apple Intelligence on this device"
    public static let model = "apple-foundation-model"

    /// What the phone's model is being used for. Each one is asked of the district first.
    public enum Use: String, Sendable, CaseIterable, Hashable {
        /// Picking which place in the app a sentence is about.
        case navigate
        /// Ideas to check while troubleshooting a work order. Only a draft: the technician decides.
        case troubleshoot
        /// A first answer in a work order's Help chat. ChatGPT or Claude answer only when asked.
        case help
        /// A spoken or typed note made tidy for the work order. The person reads it before saving or closing.
        case tidyNote
        /// A Spanish note put into English, when the phone has no Spanish download for Apple's translation.
        case translate
        /// A short read-out of a work order, or of what is waiting on the person.
        case summarize
        /// Looking up the person's own answers for a question the stacks' phrases did not place, and one lead
        /// sentence written from what came back. The answers are shown as the server sent them.
        case ask

        /// The district's name for the use (ai.approved_use_cases). Everything but navigating is a draft a person
        /// reads and decides on.
        public var useCase: String {
            self == .navigate ? "classification_suggestions" : "drafting"
        }

        var action: String {
            self == .navigate ? "suggest" : "draft"
        }
    }

    public static func checkArgs(_ use: Use) -> JSONValue {
        .object([
            "p_vendor": .string(vendor),
            "p_model": .string(model),
            "p_use_case": .string(use.useCase),
            "p_action": .string(use.action),
            "p_data_categories": .array([]),
        ])
    }

    /// Why the district's check said no, in its own words, or nil when it said yes.
    public static func refusal(_ reply: JSONValue) -> String? {
        if reply["allowed"]?.bool == true { return nil }
        let reasons = (reply["reasons"]?.array ?? []).compactMap(\.string)
        if let first = reasons.first { return first }
        return reply["reason"]?.string ?? "Your district has not turned on Apple Intelligence for K12 Stack."
    }
}

/// Troubleshooting ideas for a work order, written on the phone.
public enum Troubleshoot {
    public static let instructions = """
    You help a school district maintenance technician who is standing at the job.
    Give up to five short things to check to find the cause, the quickest and safest first.
    Each is one plain sentence a technician can act on. Use no part numbers and no brand names.
    When the work touches electrical power, gas, refrigerant, moving parts or heights, the first item says to make it safe first (lockout and tagout, ladder, gloves).
    When the problem could hurt someone, say to stop and call a supervisor.
    These are only ideas. The technician decides what to do.
    """

    /// What the model is shown: the work order's own words. No names of people.
    public static func prompt(for order: WorkOrder) -> String {
        var lines = ["Work order: \(order.title)"]
        if !order.detail.isEmpty { lines.append("What the requester said: \(order.detail)") }
        if !order.category.isEmpty { lines.append("Category: \(order.category)") }
        if !order.kind.isEmpty { lines.append("Kind: \(order.kind)") }
        if let asset = order.assetName, !asset.isEmpty { lines.append("Equipment: \(asset)") }
        if !order.note.isEmpty { lines.append("Notes so far: \(order.note)") }
        lines.append("What should I check first?")
        return lines.joined(separator: "\n")
    }

    /// The model's answer as separate ideas, when it came back as plain text.
    public static func ideas(from text: String) -> [String] {
        let lines = text.split(whereSeparator: \.isNewline).map { line -> String in
            var cleaned = String(line).trimmingCharacters(in: .whitespaces)
            cleaned = Pattern.replace("^([-*•]|\\d+[.)])\\s*", in: cleaned, with: "")
            return cleaned.trimmingCharacters(in: .whitespaces)
        }
        return Array(lines.filter { !$0.isEmpty }.prefix(5))
    }

    /// A note to close the work order with, made from what the technician did. Only a draft to edit.
    public static func draftNote(ideasTried: [String], partsUsed: [UsedPart]) -> String {
        var parts: [String] = []
        if !ideasTried.isEmpty { parts.append("Checked: " + ideasTried.joined(separator: "; ") + ".") }
        if !partsUsed.isEmpty {
            let used = partsUsed.map { part in
                let qty = JSONValue.number(part.quantity).text ?? "1"
                return "\(qty) \(part.name)"
            }
            parts.append("Used " + used.joined(separator: ", ") + ".")
        }
        return parts.joined(separator: " ")
    }
}

/// The card behind something waiting on the person (my_work_review): the stack's own checks and its advice.
public struct ToDoReview: Sendable, Equatable {
    public var allowed: Bool
    public var reason: String?
    public var card: CheckCard?
    /// The stack's own pick, when it gives one: "approve", "hold" or "decline".
    public var recommend: String?
    /// Files filed with the record, to open before deciding (federal documentation, 0255).
    public var files: [RecordFile] = []
    /// Who is on first once it is decided, in the stack's own words.
    public var next: WhoIsNext?

    public init(json: JSONValue, title: String) {
        allowed = json["allowed"]?.bool ?? false
        reason = json["reason"]?.string
        guard allowed, let review = json["review"], !review.isNull else {
            card = nil
            return
        }
        recommend = review["rec"]?["recommend"]?.string
        files = RecordFile.list(review["files"])
        next = WhoIsNext(json: review["next"])
        let lines: [CheckLine] = (review["facts"]?.array ?? []).compactMap { pair in
            guard let items = pair.array, items.count >= 2, let label = items[0].text else { return nil }
            return CheckLine(label: label, value: items[1].text ?? "")
        }
        let rec = review["rec"]
        let reasons: [CheckReason] = (rec?["reasons"]?.array ?? []).map { row in
            CheckReason(name: row["name"]?.string ?? "", ok: row["ok"]?.bool, text: row["text"]?.string ?? "", fix: row["fix"]?.string)
        }
        card = CheckCard(title: title, lines: lines, verdict: rec?["verdict"]?.string ?? "", tone: rec?["tone"]?.string ?? "ok",
                         summary: rec?["summary"]?.string ?? "", reasons: reasons)
    }

    /// What the phone itself can do with this kind of to-do. Anything else is finished in K12 Stack on the web.
    public enum Action: Sendable, Equatable {
        /// Open the work order screen (start, close, assign).
        case workOrder(String)
        /// Approve or deny a leave request with the HR stack's own functions.
        case leave(String)
        /// Upload and enter the contract's next pay application (Capital 0250).
        case payApp(String)
        /// Release a payment run with Face ID (Finance 0251).
        case release(String)
        /// A driver's pre-trip or post-trip inspection of a bus (Transportation 0244).
        case inspection(vehicle: String, kind: Inspection.Kind)
        /// Open the IT ticket screen (Technology 0253): timer, supplies, a note, resolving or assigning it.
        case ticket(String)
        /// Choose the account for a requisition no coding rule covers (Finance 0254, 0123).
        case coding(String)
        /// Resolve an invoice that failed the three-way match or looks like a duplicate (Finance 0254, 0003).
        case invoiceException(String)
        /// Write or file one objective's review in a review window (Planning 0215, 0255).
        case planningReview(objective: String, window: String)
        /// File documentation for a federal requirement and submit it for review (Federal Programs 0221, 0255).
        case federalEvidence(String)
        /// Transportation puts buses and drivers on a requested trip (Transportation 0245).
        case tripSchedule(String)
        /// A bus incident a campus files in Student Records (Transportation 0246).
        case busIncident(String)
        /// An appraisal step (Elevate 0191): the employee's own appraisal, one the person appraises, a visit's
        /// feedback to share, or a conference to record.
        case elevate(ElevateStep)
        /// Walk a campus and rate each area for cleanliness (Work Order Stack 0270).
        case cleanliness(location: String)
        /// This week's door walk at a campus, or a fixed door or lock to re-check (Safety 0275).
        case doorWalk(campus: String)
        case recheck(String)
        /// A contract in review: to read, or sent back to this person to fix (Procurement 0311).
        case contract(id: String, fix: Bool)
        /// A document waiting on the person's signature, signed on the phone with Face ID (Core 0204, 0299).
        case signature(envelope: String)
        /// Substitutes' days to confirm for pay (Employee 0323).
        case subDays
        /// Answer IT on a ticket this person sent (Technology 0358).
        case myTicket(String)
        /// How-to guides to approve, or one sent back to its writer (Employee 0358).
        case guideDesk
        /// The screen that shows a supervisor's own people, their weeks and extra work (Employee 0323).
        case myTeam
        /// A form to fill in, an answer to approve, or a form to approve before it goes out (Core 0376).
        case form(DistrictForms.Open)
        case web
    }

    public static func action(for item: WorkItem) -> Action {
        switch item.source {
        case "facilities.assign", "facilities.mine": return .workOrder(item.key)
        case "people.absences": return .leave(item.key)
        case "safety.doors":
            // "ss-doors:<campus>" or "ss-recheck:<report>".
            guard let step = Safety.step(fromKey: item.key) else { return .web }
            return step.kind == "doors" ? .doorWalk(campus: step.id) : .recheck(step.id)
        case "facilities.cleanliness":
            // "cleanliness:<location>", a campus due its cleanliness inspection.
            return Cleanliness.location(fromKey: item.key).map { Action.cleanliness(location: $0) } ?? .web
        case "technology.tickets":
            // The key is the ticket's id ("IT-1843").
            return item.key.isEmpty ? .web : .ticket(item.key)
        case "capital.pay_app_entry":
            // "Enter:CC-100", the guided step that is the person's own.
            let cc = Decision.record(item)
            return cc.hasPrefix("CC-") ? .payApp(cc) : .web
        case "capital.pay_apps":
            // "Nudge:CC-100:enter", someone asked this person to enter the pay application.
            let parts = item.key.split(separator: ":")
            if parts.count == 3, parts[0] == "Nudge", parts[2] == "enter", parts[1].hasPrefix("CC-") { return .payApp(String(parts[1])) }
            return .web
        case "finance.needs_me", "finance.payment_release", "finance.invoice_inbox":
            // Business and Finance's own steps are taken on the website (Thomas, Dec 19). A department approving a
            // requisition is decided on the card itself, with Face ID (0273).
            return .web
        case "procurement.contract_review":
            // "Contract:CR-1" or "ContractFix:CR-1".
            return ContractReview.step(fromKey: item.key).map { Action.contract(id: $0.id, fix: $0.fix) } ?? .web
        case "planning.review":
            // "<objective>:<window>", a review the person writes.
            return PlanningReviewForm.ids(fromKey: item.key).map { Action.planningReview(objective: $0.objective, window: $0.window) } ?? .web
        case "federal_programs.evidence":
            // The requirement's id.
            return UUID(uuidString: item.key) == nil ? .web : .federalEvidence(item.key)
        case "transportation.inspections":
            // "tr-inspection:<bus>:<day>:Pre-trip", today's inspection the driver still owes.
            return Inspection.fromKey(item.key).map { Action.inspection(vehicle: $0.vehicle, kind: $0.kind) } ?? .web
        case "transportation.trips":
            // "tr-trip:TRIP-4:schedule". Approving is decided on the card itself.
            guard FieldTrip.step(fromKey: item.key) == "schedule", let trip = FieldTrip.id(fromKey: item.key) else { return .web }
            return .tripSchedule(trip)
        case "transportation.incidents":
            // "tr-incident:<incident>:<campus>", a bus incident the campus files in Student Records.
            return BusIncident.id(fromKey: item.key).map(Action.busIncident) ?? .web
        case Signatures.ToDo.source:
            // "sign:<envelope>" is signed here with Face ID; "website:<envelope>" moves money, so it's signed on the website.
            guard let step = Signatures.ToDo.step(item), step.onPhone else { return .web }
            return .signature(envelope: step.envelope)
        case "employee.sub_days": return .subDays
        case "technology.ticket_answer": return item.key.isEmpty ? .web : .myTicket(item.key)
        case "employee.guides": return .guideDesk
        case "core.forms": return DistrictForms.Open(key: item.key).map(Action.form) ?? .web
        case "people.extra_duty":
            // "confirm:<job>" needs the day the work was finished, so it opens My team; "decide:<job>" is on the card.
            return item.key.hasPrefix("confirm:") ? .myTeam : .web
        case "elevate.appraisal":
            // "step:<what>", "acknowledge:<evaluation>", "<evaluation>:<what>", "<visit>:feedback", "<conference>:conference".
            return ElevateStep.from(key: item.key).map(Action.elevate) ?? .web
        default: return .web
        }
    }

    public static func approveArgs(_ id: String, note: String?) -> JSONValue {
        var args: [String: JSONValue] = ["p_id": .string(id)]
        if let note, !note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { args["p_note"] = .string(note) }
        return .object(args)
    }

    public static func denyArgs(_ id: String, note: String) -> JSONValue {
        .object(["p_id": .string(id), "p_note": .string(note)])
    }

    public static func reviewArgs(_ item: WorkItem) -> JSONValue {
        .object(["p_source": .string(item.source), "p_key": .string(item.key)])
    }
}
