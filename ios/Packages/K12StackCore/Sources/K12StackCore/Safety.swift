import Foundation

/// Safety and Security on the phone, first part (0261, 0262, 0275): Today, the weekly door walk, re-checks and
/// reporting a door or lock. The stack's own functions, which check again who may and keep the read log.
public enum Safety {
    // MARK: Today

    public struct DutyItem: Sendable, Equatable, Identifiable {
        public var id: String
        public var title: String
        public var due: String?
        public var state: String
        public var owner: String?
    }

    public struct CampusToday: Sendable, Equatable, Identifiable {
        public var id: String
        public var name: String
        public var principal: String?
        public var overdue: Int
        public var dueSoon: Int
        public var next: [DutyItem]
        public var doors: Int
        public var doorWeek: String
        public var weeksWithout: Int
        public var openReports: Int
        public var toRecheck: Int
        public var recheckLate: Int
        public var drillsToLog: Int
        public var nextDrill: String?
        public var openIncidents: Int
        public var reunifying: Bool

        /// One line on the doors, as the principal would say it.
        public var doorLine: String {
            var parts = ["This week: \(doorWeek.lowercased())"]
            if weeksWithout > 0 { parts.append("\(weeksWithout) earlier \(weeksWithout == 1 ? "week has" : "weeks have") no inspection") }
            if openReports > 0 { parts.append("\(openReports) open \(openReports == 1 ? "report" : "reports")") }
            if toRecheck > 0 { parts.append("\(toRecheck) to re-check" + (recheckLate > 0 ? ", \(recheckLate) late" : "")) }
            return parts.joined(separator: ". ") + "."
        }
    }

    /// The district's own duties, for the department.
    public struct District: Sendable, Equatable {
        public var overdue: Int
        public var dueSoon: Int
        public var next: [DutyItem]
    }

    public struct Today: Sendable, Equatable {
        public var allowed: Bool
        public var year: String
        public var wholeDistrict: Bool
        public var campuses: [CampusToday]
        public var district: District?

        public init(json: JSONValue) {
            // ss_today returns null for anyone who may not open Safety.
            allowed = json["today"] != nil
            year = json["year"]?.string ?? ""
            wholeDistrict = json["whole_district"]?.bool ?? false
            campuses = (json["campuses"]?.array ?? []).compactMap { row in
                guard let id = row["campus"]?.text else { return nil }
                let cal = row["calendar"]
                let doors = row["doors"]
                let drills = row["drills"]
                let incidents = row["incidents"]
                var nextDrill: String?
                if let kind = drills?["next"]?["kind"]?.string, let day = drills?["next"]?["day"]?.string {
                    nextDrill = "\(kind), \(PlainDay.words(day))"
                }
                return CampusToday(id: id, name: row["name"]?.string ?? "", principal: row["principal"]?.string,
                                   overdue: Safety.int(cal?["overdue"]), dueSoon: Safety.int(cal?["due_soon"]),
                                   next: Safety.items(cal?["next"]),
                                   doors: Safety.int(doors?["doors"]), doorWeek: doors?["week"]?["state"]?.string ?? "No doors on the register",
                                   weeksWithout: Safety.int(doors?["weeks_without"]), openReports: Safety.int(doors?["open_reports"]),
                                   toRecheck: Safety.int(doors?["to_recheck"]), recheckLate: Safety.int(doors?["recheck_late"]),
                                   drillsToLog: Safety.int(drills?["to_log"]), nextDrill: nextDrill,
                                   openIncidents: Safety.int(incidents?["open"]), reunifying: incidents?["reunifying"]?.bool ?? false)
            }
            if let d = json["district"], d["open"] != nil {
                district = District(overdue: Safety.int(d["overdue"]), dueSoon: Safety.int(d["due_soon"]), next: Safety.items(d["next"]))
            } else {
                district = nil
            }
        }
    }

    static func items(_ json: JSONValue?) -> [DutyItem] {
        (json?.array ?? []).compactMap { row in
            guard let id = row["id"]?.text, let title = row["title"]?.string else { return nil }
            return DutyItem(id: id, title: title, due: row["due_on"]?.string, state: row["state"]?.string ?? "",
                            owner: row["owner_name"]?.string)
        }
    }

    static func int(_ json: JSONValue?) -> Int { Int(json?.number ?? 0) }

    // MARK: The door walk

    public struct WalkCampus: Sendable, Equatable, Identifiable {
        public var id: String
        public var name: String
        public var doors: Int
        public var week: String
    }

    /// ss_door_walk() with no campus: where the person may record a walk.
    public static func walkCampuses(_ json: JSONValue) -> [WalkCampus] {
        (json.array ?? []).compactMap { row in
            guard let id = row["campus"]?.text else { return nil }
            return WalkCampus(id: id, name: row["name"]?.string ?? "", doors: int(row["doors"]), week: row["week"]?.string ?? "")
        }
    }

    public struct Door: Sendable, Equatable, Identifiable {
        public var id: String
        public var number: String
        public var location: String
        public var primaryEntrance: Bool
        public var openReport: String?
    }

    public struct Walk: Sendable, Equatable {
        public var allowed: Bool
        public var campus: String
        public var name: String
        public var today: String
        public var week: String
        public var problems: [String]
        public var doors: [Door]

        public init(json: JSONValue) {
            allowed = json["campus"] != nil
            campus = json["campus"]?.text ?? ""
            name = json["name"]?.string ?? ""
            today = json["today"]?.string ?? ""
            week = json["week"]?["state"]?.string ?? ""
            problems = (json["problems"]?.array ?? []).compactMap(\.string)
            doors = (json["doors"]?.array ?? []).compactMap { row in
                guard let id = row["id"]?.text else { return nil }
                return Door(id: id, number: row["number"]?.text ?? "", location: row["location"]?.string ?? "",
                            primaryEntrance: row["primary_entrance"]?.bool ?? false, openReport: row["open_report"]?.string)
            }
        }
    }

    /// One door's answer on the walk. ok nil means not answered yet.
    public struct DoorAnswer: Sendable, Equatable {
        public var ok: Bool?
        public var problem: String = ""
        public var note: String = ""
        public init(ok: Bool? = nil) { self.ok = ok }

        public var complete: Bool {
            guard let ok else { return false }
            return ok || !problem.isEmpty
        }
    }

    /// The arguments for ss_record_inspection's weekly walk, or nil until every door is answered.
    public static func walkArgs(_ walk: Walk, answers: [String: DoorAnswer], duringSchoolHours: Bool, note: String) -> JSONValue? {
        guard walk.allowed, !walk.doors.isEmpty, walk.doors.allSatisfy({ answers[$0.id]?.complete == true }) else { return nil }
        let results: [JSONValue] = walk.doors.map { door in
            let a = answers[door.id] ?? DoorAnswer()
            var row: [String: JSONValue] = ["door": .string(door.id), "ok": .bool(a.ok ?? false)]
            if a.ok == false { row["problem"] = .string(a.problem) }
            let n = a.note.trimmingCharacters(in: .whitespacesAndNewlines)
            if !n.isEmpty { row["note"] = .string(n) }
            return .object(row)
        }
        var args: [String: JSONValue] = ["p_campus": .string(walk.campus), "p_kind": .string("Weekly exterior doors"),
                                         "p_day": .string(walk.today), "p_during_school_hours": .bool(duringSchoolHours),
                                         "p_results": .array(results)]
        let n = note.trimmingCharacters(in: .whitespacesAndNewlines)
        if !n.isEmpty { args["p_note"] = .string(n) }
        return .object(args)
    }

    public static func walkRecorded(_ json: JSONValue) -> String {
        guard json["allowed"]?.bool == true else { return json["reason"]?.string ?? "K12 Stack did not record the walk." }
        let checked = int(json["checked"])
        let failed = int(json["failed"])
        var words = failed == 0
            ? "Recorded. All \(checked) doors were closed, latched and locked."
            : "Recorded. \(failed) of \(checked) doors had a problem, and each is now a report that goes to repair and then a re-check."
        if json["counts_for_week"]?.bool == false {
            words += " A walk outside school hours doesn't count for the week."
        }
        return words
    }

    // MARK: Reports of a door or lock

    public struct Step: Sendable, Equatable, Identifiable {
        public var at: String
        public var by: String
        public var step: String
        public var note: String?
        public var id: String { at + step }
    }

    public struct Report: Sendable, Equatable, Identifiable {
        public var id: String
        public var campus: String
        public var what: String
        public var problem: String
        public var detail: String?
        public var place: String?
        public var status: String
        public var workOrder: String?
        public var reportedBy: String?
        public var reportedOn: String?
        public var fixedBy: String?
        public var fixNote: String?
        public var recheckDue: String?
        public var recheckLate: Bool
        public var mineToRecheck: Bool
        public var steps: [Step]

        public var awaitingRecheck: Bool { status == "Fixed, awaiting re-check" }
    }

    public static func reports(_ json: JSONValue) -> (allowed: Bool, canWork: Bool, reports: [Report]) {
        let allowed = json["reports"] != nil
        let reports: [Report] = (json["reports"]?.array ?? []).compactMap { row in
            guard let id = row["id"]?.text else { return nil }
            let steps: [Step] = (row["steps"]?.array ?? []).compactMap { s in
                guard let step = s["step"]?.string else { return nil }
                return Step(at: s["at"]?.string ?? "", by: s["by"]?.string ?? "", step: step, note: s["note"]?.string)
            }
            return Report(id: id, campus: row["campus_name"]?.string ?? "", what: row["what"]?.string ?? "",
                          problem: row["problem"]?.string ?? "", detail: row["detail"]?.string, place: row["where"]?.string,
                          status: row["status"]?.string ?? "", workOrder: row["work_order"]?.text,
                          reportedBy: row["reported_by"]?.string, reportedOn: row["reported_on"]?.string,
                          fixedBy: row["fixed_by"]?.string, fixNote: row["fix_note"]?.string,
                          recheckDue: row["recheck_due"]?.string, recheckLate: row["recheck_late"]?.bool ?? false,
                          mineToRecheck: row["mine_to_recheck"]?.bool ?? false, steps: steps)
        }
        return (allowed, json["can"]?["work"]?.bool ?? false, reports)
    }

    public static func recheckArgs(id: String, passed: Bool, note: String) -> JSONValue {
        var args: [String: JSONValue] = ["p_id": .string(id), "p_ok": .bool(passed)]
        let n = note.trimmingCharacters(in: .whitespacesAndNewlines)
        if !n.isEmpty { args["p_note"] = .string(n) }
        return .object(args)
    }

    public static func markFixedArgs(id: String, note: String) -> JSONValue {
        .object(["p_id": .string(id), "p_note": .string(note.trimmingCharacters(in: .whitespacesAndNewlines))])
    }

    public struct Choice: Sendable, Equatable, Identifiable {
        public var id: String
        public var name: String
    }

    public struct ReportOptions: Sendable, Equatable {
        public var allowed: Bool
        public var problems: [String]
        public var campuses: [Choice]

        public init(json: JSONValue) {
            allowed = json["problems"] != nil
            problems = (json["problems"]?.array ?? []).compactMap(\.string)
            campuses = (json["campuses"]?.array ?? []).compactMap { row in
                guard let id = row["campus"]?.text else { return nil }
                return Choice(id: id, name: row["name"]?.string ?? "")
            }
        }
    }

    /// ss_report_deficiency's arguments, or nil until the campus, the problem, a sentence and where are given.
    public static func reportArgs(campus: String, problem: String, detail: String, place: String) -> JSONValue? {
        let d = detail.trimmingCharacters(in: .whitespacesAndNewlines)
        let w = place.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !campus.isEmpty, !problem.isEmpty, d.count >= 10, w.count >= 3 else { return nil }
        return .object(["p_campus": .string(campus), "p_problem": .string(problem), "p_detail": .string(d), "p_where": .string(w)])
    }

    // MARK: To-dos

    /// "ss-doors:<campus>" and "ss-recheck:<report>" (0275).
    public static func step(fromKey key: String) -> (kind: String, id: String)? {
        let parts = key.split(separator: ":", maxSplits: 1).map(String.init)
        guard parts.count == 2, UUID(uuidString: parts[1]) != nil else { return nil }
        switch parts[0] {
        case "ss-doors": return ("doors", parts[1])
        case "ss-recheck": return ("recheck", parts[1])
        default: return nil
        }
    }
}
