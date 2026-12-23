import Foundation

// People leaving (0350): notice, the last day, End access now and a pause, with the website's own calls
// (app/hr-leaving.js). The server works out who may, when access ends and what the stacks hear; this only asks and shows.

extension HRScreens {
    /// Someone working out their notice.
    public struct LeavingPerson: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var name: String
        public var title: String
        public var reason: String?
        public var noticeDate: String?
        public var lastDay: String
        public var daysLeft: Int
        public var accessEnds: String
        /// What nobody has taken over yet, such as a campus they lead.
        public var flags: [String]

        public var whenWords: String {
            let left = daysLeft <= 0 ? "today" : (daysLeft == 1 ? "tomorrow" : "in \(daysLeft) days")
            return "Last day \(HRScreens.day(lastDay)), \(left)"
        }

        public var moreWords: String {
            [title.isEmpty ? nil : title, reason, noticeDate.map { "notice \(HRScreens.day($0))" }].compactMap { $0 }.joined(separator: " · ")
        }
    }

    /// Someone whose access is paused. They are still employed.
    public struct PausedPerson: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var name: String
        public var title: String
        public var since: String?
        public var reason: String
        public var pausedBy: String?

        public var moreWords: String {
            ["Since \(HRScreens.moment(since))", pausedBy, reason].compactMap { $0 }.joined(separator: " · ")
        }
    }

    /// What is left to do after someone leaves (0355). The server keeps who did each line.
    public struct Checklist: Sendable, Equatable, Hashable {
        public struct Line: Sendable, Equatable, Hashable, Identifiable {
            public var id: Int
            public var item: String
            public var more: String
            public var done: Bool
        }
        public var id: String
        public var complete: Bool
        public var lines: [Line]

        init?(json: JSONValue?) {
            guard let json, let id = HRScreens.id(json["id"]) else { return nil }
            self.id = id
            complete = HRScreens.flag(json["complete"])
            lines = (json["items"]?.array ?? []).enumerated().compactMap { index, row in
                guard let item = HRScreens.text(row["item"]) else { return nil }
                let by = HRScreens.text(row["done_by"]).map { "Done by \($0.replacingOccurrences(of: " (demo)", with: ""))" }
                return Line(id: index, item: item, more: [HRScreens.text(row["authority"]), by, HRScreens.text(row["note"])].compactMap { $0 }.joined(separator: " · "),
                            done: HRScreens.flag(row["done"]))
            }
        }

        public var doneWords: String { complete ? "Checklist done" : "\(lines.filter(\.done).count) of \(lines.count) done" }
    }

    /// Someone who left, and when their access ended.
    public struct LeftPerson: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var name: String
        public var title: String
        public var reason: String?
        public var note: String?
        public var lastDay: String?
        public var accessEnded: String
        public var endedNow: Bool
        public var wasStillOn: Bool
        public var checklist: Checklist? = nil

        public var moreWords: String {
            var out = ["Access ended \(accessEnded)"]
            if wasStillOn { out.append("their account was still on") }
            if let reason { out.append(reason) }
            if let note { out.append(note) }
            return out.joined(separator: " · ")
        }
    }

    public struct LeavingScreen: Sendable, Equatable {
        public var allowed: Bool
        public var canAct: Bool
        public var today: String?
        /// The district's hour on the last day (12 to 24); 24 is midnight at the end of the day.
        public var endsHour: Int
        public var reasons: [String]
        public var leaving: [LeavingPerson]
        public var paused: [PausedPerson]
        public var left: [LeftPerson]

        public static let usualReasons = ["Resignation", "Retirement", "End of contract", "Non-renewal", "Termination", "Other"]

        public init(json: JSONValue) {
            allowed = HRScreens.flag(json["allowed"])
            canAct = HRScreens.flag(json["can_act"])
            today = HRScreens.text(json["today"])
            endsHour = HRScreens.number(json["ends_hour"]).map { Int($0) } ?? 24
            let listed = HRScreens.words(json["reasons"])
            reasons = listed.isEmpty ? LeavingScreen.usualReasons : listed
            leaving = (json["leaving"]?.array ?? []).compactMap { row in
                guard let id = HRScreens.id(row["person"]), let last = HRScreens.text(row["last_day"]) else { return nil }
                return LeavingPerson(id: id, name: LeavingScreen.who(row), title: HRScreens.text(row["title"]) ?? "", reason: HRScreens.text(row["reason"]),
                                     noticeDate: HRScreens.text(row["notice_date"]), lastDay: last, daysLeft: HRScreens.int(row["days_left"]),
                                     accessEnds: HRScreens.text(row["access_ends_text"]) ?? "", flags: HRScreens.words(row["flags"]))
            }
            paused = (json["paused"]?.array ?? []).compactMap { row in
                guard let id = HRScreens.id(row["person"]) else { return nil }
                return PausedPerson(id: id, name: LeavingScreen.who(row), title: HRScreens.text(row["title"]) ?? "", since: HRScreens.text(row["since"]),
                                    reason: HRScreens.text(row["reason"]) ?? "",
                                    pausedBy: HRScreens.text(row["paused_by"]).map { $0.replacingOccurrences(of: " (demo)", with: "") })
            }
            left = (json["left"]?.array ?? []).compactMap { row in
                guard let id = HRScreens.id(row["person"]) else { return nil }
                let how = HRScreens.text(row["how"])
                return LeftPerson(id: id, name: LeavingScreen.who(row), title: HRScreens.text(row["title"]) ?? "", reason: HRScreens.text(row["reason"]),
                                  note: HRScreens.text(row["note"]), lastDay: HRScreens.text(row["last_day"]),
                                  accessEnded: HRScreens.text(row["access_ended_text"]) ?? "", endedNow: how == "Ended now", wasStillOn: how == "Before 0350",
                                  checklist: Checklist(json: row["checklist"]))
            }
        }

        private static func who(_ row: JSONValue) -> String {
            (HRScreens.text(row["name"]) ?? "Someone").replacingOccurrences(of: " (demo)", with: "")
        }

        /// "at midnight at the end of that day" or "at 5:00 PM that day".
        public var endsWords: String {
            if endsHour >= 24 { return "at midnight at the end of that day" }
            let hour = endsHour > 12 ? endsHour - 12 : endsHour
            return "at \(hour):00 \(endsHour >= 12 ? "PM" : "AM") that day"
        }

        /// The last day of the person who holds a position, once notice is in.
        public func lastDay(of person: String?) -> String? {
            guard let person else { return nil }
            return leaving.first(where: { $0.id == person })?.lastDay
        }
    }

    // MARK: Forms

    /// Notice for the person who holds a position. Nil when the position is vacant.
    public static func leavingForm(_ p: Position, _ s: LeavingScreen) -> Form? {
        guard let person = p.holder else { return nil }
        let name = p.holderName ?? "this employee"
        let had = s.leaving.first(where: { $0.id == person })
        return Form("Leaving: \(name)",
                    intro: "Until the last day nothing changes: they sign in, clock in and are paid as usual. After it, the position opens and their roles and classes end. Nothing they did is deleted.",
                    fields: [
                        Field("g", "Notice given", .date, value: had?.noticeDate ?? s.today),
                        Field("d", "Last day worked", .date, required: true, help: "Access ends \(s.endsWords).", value: had?.lastDay),
                        Field("r", "Reason", .choice(s.reasons.map { Option($0) }), required: true, value: had?.reason),
                    ],
                    submit: "Save last day",
                    confirm: "This records \(name)'s last day. Payroll is told now, and their access ends by itself after it.",
                    steps: { v in
                        guard let last = HRScreens.answer(v, "d") else { return nil }
                        return [Step(.record_departure_notice, .object(["p_person": .string(person), "p_notice_date": HRScreens.opt(v, "g"),
                                                                        "p_last_day": .string(last), "p_reason": HRScreens.opt(v, "r")]))]
                    },
                    done: { r in "Saved. Access ends \(HRScreens.text(r["access_ends_text"]) ?? "after the last day"). Payroll was told." })
    }

    public static func changeLastDayForm(_ p: LeavingPerson) -> Form {
        Form("Change last day: \(p.name)",
             intro: "Payroll is told the new day.",
             fields: [Field("d", "Last day worked", .date, required: true, value: p.lastDay)],
             steps: { v in
                 guard let last = HRScreens.answer(v, "d") else { return nil }
                 return [Step(.change_last_day, .object(["p_person": .string(p.id), "p_last_day": .string(last)]))]
             },
             done: { r in "Saved. Access ends \(HRScreens.text(r["access_ends_text"]) ?? "after the last day")." })
    }

    public static func stayingForm(_ p: LeavingPerson) -> Form {
        Form("\(p.name) is staying",
             intro: "Their access, pay and position go on as they were.",
             submit: "Take the notice back",
             confirm: "This takes \(p.name)'s notice back. Payroll is told they are staying.",
             steps: HRScreens.one(.cancel_notice, ["p_person": .string(p.id)]),
             done: { _ in "Done. Payroll was told they are staying." })
    }

    public static func endAccessNowForm(person: String, name: String, _ s: LeavingScreen) -> Form {
        Form("End access now: \(name)",
             intro: "They are signed out everywhere right away, and today becomes their last day. For a contract employee, pause access until the Board or the hearing process is done: pausing is not a dismissal.",
             fields: [
                Field("r", "Reason", .choice(s.reasons.map { Option($0) }), required: true, value: "Termination"),
                Field("n", "Note for Human Resources", .longText),
             ],
             submit: "End access now",
             confirm: "\(name) is signed out everywhere right away, and today becomes their last day. Payroll is told.",
             steps: { v in
                 [Step(.end_access_now, .object(["p_person": .string(person), "p_reason": HRScreens.opt(v, "r"), "p_note": HRScreens.opt(v, "n")]))]
             },
             done: { _ in "\(name) is signed out everywhere. Payroll was told." })
    }

    public static func pauseAccessForm(person: String, name: String) -> Form {
        Form("Pause access: \(name)",
             intro: "For leave during an investigation, or an account someone else may have. They stay employed, keep their position and are paid as usual.",
             fields: [Field("r", "Why (Human Resources sees this; they do not)", .longText, required: true)],
             submit: "Pause access",
             confirm: "\(name) can't sign in until you turn access back on.",
             steps: { v in
                 guard let why = HRScreens.answer(v, "r") else { return nil }
                 return [Step(.pause_access, .object(["p_person": .string(person), "p_reason": .string(why)]))]
             },
             done: { _ in "\(name) can't sign in until you turn access back on." })
    }

    public static func tickForm(_ line: Checklist.Line, _ list: Checklist, name: String) -> Form {
        Form(line.done ? "Not done after all" : "Mark it done",
             intro: "\(line.item). For \(name), who left.",
             fields: line.done ? [] : [Field("n", "Note")],
             submit: line.done ? "Mark not done" : "Mark done",
             steps: { v in
                 [Step(.tick_departure_item, .object(["p_checklist": .string(list.id), "p_item": .number(Double(line.id)), "p_done": .bool(!line.done), "p_note": HRScreens.opt(v, "n")]))]
             },
             done: { r in r["complete"]?.bool == true ? "Everything on the list is done." : "Saved." })
    }

    public static func resumeAccessForm(_ p: PausedPerson) -> Form {
        Form("Turn access back on: \(p.name)",
             intro: "They sign in as before.",
             submit: "Turn access back on",
             steps: HRScreens.one(.resume_access, ["p_person": .string(p.id)]),
             done: { _ in "Access is on again. They sign in as before." })
    }
}
