import Foundation

/// A person in the made-up demo district (demo_people). Each one is listed once, by the work they do, not by stack;
/// what they can see and do once chosen is set by their role on the server, as for anyone else.
public struct DemoPerson: Sendable, Equatable, Identifiable, Hashable {
    public var key: String
    public var name: String
    public var title: String
    public var area: String
    public var id: String { key }

    public init(key: String, name: String, title: String, area: String) {
        self.key = key
        self.name = name
        self.title = title
        self.area = area
    }

    /// The people, each once, with what they see in a few words where the app knows them (`groups`).
    public static func list(from reply: JSONValue) -> [DemoPerson] {
        var seen: Set<String> = []
        return (reply.array ?? []).compactMap { row in
            guard let key = row["key"]?.string, !key.isEmpty, seen.insert(key).inserted else { return nil }
            let name = row["name"]?.string ?? key
            let place = places[key]
            return DemoPerson(key: key, name: name, title: place?.sees ?? row["title"]?.string ?? "",
                              area: place?.group ?? moreRoles)
        }
    }

    /// The people grouped by the work they do, in the order of `groups`. Someone the app doesn't know yet is still
    /// listed, at the end.
    public static func sections(_ people: [DemoPerson]) -> [(area: String, people: [DemoPerson])] {
        let last = places.count
        let inOrder = people.enumerated().sorted {
            let a = places[$0.element.key]?.order ?? last, b = places[$1.element.key]?.order ?? last
            return a == b ? $0.offset < $1.offset : a < b
        }.map(\.element)
        var order: [String] = []
        var found: [String: [DemoPerson]] = [:]
        for person in inOrder {
            if found[person.area] == nil { order.append(person.area) }
            found[person.area, default: []].append(person)
        }
        return order.map { ($0, found[$0] ?? []) }
    }

    /// Find a role: the people whose title, group or description has every word typed. No words, everyone.
    public static func matching(_ text: String, in people: [DemoPerson]) -> [DemoPerson] {
        let words = text.lowercased().split(whereSeparator: \.isWhitespace)
        guard !words.isEmpty else { return people }
        return people.filter { person in
            let all = "\(person.name) \(person.title) \(person.area)".lowercased()
            return words.allSatisfy { all.contains($0) }
        }
    }

    static let moreRoles = "More roles"

    /// Someone who works in several stacks has several demo logins, and the server's list may pick another of them than
    /// the web page does.
    private static let sameLogin = ["safety_principal": "campus_principal", "campus_chro": "hr_chief"]

    private struct Place: Sendable {
        let group: String
        let sees: String
        let order: Int
    }

    private static let places: [String: Place] = {
        var all: [String: Place] = [:]
        for group in groups {
            for row in group.people where row.count == 2 {
                let place = Place(group: group.name, sees: row[1], order: all.count)
                all[row[0]] = place
            }
        }
        for (login, known) in sameLogin { all[login] = all[known] }
        return all
    }()

    /// The web demo's front page (app/roles.js): its people by the work they do, and what each one sees.
    /// app/tests/roles.test.mjs fails when the two differ.
    static let groups: [DemoGroup] = [
        DemoGroup("District leadership", [
            ["supt_business_office", "The whole district at a glance, and every record when you ask for it."],
            ["bo_finance_chief", "Budgets, second approvals and releasing payments."],
            ["wo_chief", "Maintenance, rentals and construction in one view."],
            ["hr_chief", "Staffing, absences and coverage at every campus."],
            ["it_chief", "The technology department and what it owes the schools."],
            ["learning_cao", "Instruction, grading and growth across campuses."],
        ]),
        DemoGroup("At a school", [
            ["campus_principal", "Your campus: who is out, attendance, safety checks and your campus plan."],
            ["campus_ap", "Absences, sub coverage and the appraisals you carry."],
            ["campus_teacher", "Your classes and gradebook, your pay and leave, and a quick way to report a problem."],
            ["elevate_coach", "Coaching visits and growth plans for the teachers you support."],
            ["campus_counselor", "Your day and your campus staff list."],
            ["campus_secretary", "Open sub jobs, who can fill them, and the front office student records."],
            ["campus_attendance", "Who is out today."],
            ["campus_custodian", "Clock in and out, paydays and leave."],
            ["hr_hourly", "Clock in and out, this week's hours, timesheets and leave."],
            ["campus_sub", "Jobs you can accept, your availability, schedule and earnings."],
            ["hr_hiring_manager", "Hiring for your campus: applicants, interviews and references."],
        ]),
        DemoGroup("Buildings, rentals and construction", [
            ["wo_director", "Every open work order, what is late, and the condition of each campus."],
            ["wo_supervisor", "How clean each campus is, area by area, and which one needs attention."],
            ["wo_tech", "The jobs assigned to you, the parts they need and the inspections due."],
            ["fr_director", "Requests to approve, fee waivers, venues and rates."],
            ["fr_coordinator", "Bookings, insurance checks and payments."],
            ["pm_director", "The bond program: budgets, transfers and commitments."],
            ["pm_manager", "Your projects, their budgets and what they have committed."],
            ["energy_manager", "The energy problems worth your time, with the evidence for each."],
            ["energy_specialist", "The exception list, bills and meter data."],
        ]),
        DemoGroup("Transportation and safety", [
            ["transportation_director", "Runs over capacity, routes with no driver and riders to confirm."],
            ["transportation_specialist", "Riders, runs and stops."],
            ["transportation_driver", "Your bus: the pre-trip, the run and the post-trip."],
            ["safety_director", "What each campus owes this week, and the rule behind it."],
            ["safety_specialist", "Door inspections, repairs and re-checks."],
        ]),
        DemoGroup("Business office and grants", [
            ["pur_manager", "Contracts, vendors and inventory."],
            ["pur_buyer", "Vendors, contracts and stock."],
            ["bo_ap_manager", "Invoices to approve and payment runs to build."],
            ["bo_ap_clerk", "Invoices to enter and code."],
            ["pay_director", "Pay runs waiting for a second person, and paychecks to void."],
            ["pay_manager", "Pay runs to approve and release, and one-time adjustments."],
            ["pay_specialist", "Pay runs to draft, adjustments, deductions and deposit choices."],
            ["planning_director", "Improvement plans waiting for you and what they still need."],
            ["planning_specialist", "Objectives, measurements and the money planned behind them."],
            ["planning_federal", "Grant requirements and the campus files to review."],
        ]),
        DemoGroup("Human resources and student services", [
            ["hr_director", "Positions, hiring, calendars and pay approvals."],
            ["hr_specialist", "Pay rates, clearances and credentials."],
            ["hr_clerk", "Credentials to enter and onboarding to check off."],
            ["student_records_director", "Student records, who opened them and what may leave the district."],
            ["elevate_director", "Appraisal dates and the frameworks they follow."],
            ["elevate_specialist", "Where each appraisal stands, by count and date."],
        ]),
        DemoGroup("Technology", [
            ["it_director", "Purchases to approve, the team map and the team's access."],
            ["it_network", "The live network map, alerts and battery backup."],
            ["it_tech", "Your tickets in the field, with time and supplies."],
            ["it_helpdesk", "Tickets to open and send to the right person."],
            ["it_purchaser", "Approved orders to place and deliveries to receive."],
        ]),
        DemoGroup("Board, legal and communications", [
            ["board_secretary", "What the next board meeting still needs."],
            ["board_specialist", "Agenda items, what each is missing and the calendar."],
            ["student_records_counsel", "Court orders to read and the rules the district follows."],
            ["pio", "Open records requests and how long each has been here."],
            ["records_specialist", "Requests to enter and move along."],
            ["comm_director", "Messages to approve and alerts to send."],
            ["comm_specialist", "Messages and alerts to draft."],
        ]),
        DemoGroup("Students and families", [
            ["family_parent", "Two children at one campus: grades, messages with teachers, the calendar, fees and lunch money."],
            ["student_high", "What is due, your grades, the school calendar and the library books you still have."],
        ]),
    ]
    // end of groups
}

struct DemoGroup: Sendable {
    let name: String
    /// Each row is a demo login's key and what that person sees.
    let people: [[String]]

    init(_ name: String, _ people: [[String]]) {
        self.name = name
        self.people = people
    }
}
