import Foundation

// Everyday grading on the phone (0590 to 0593): work for chosen students, pages that open after another step, a voice
// comment, and what a teacher draws on a page. The website has the same in app/class-steps.js, app/voice-note.js and
// app/work-ink.js, over the same server functions. The averages are the server's: the phone never works one out.

extension Classroom {
    // MARK: What comes first

    /// The step something waits for, as its teacher sees it.
    public struct After: Sendable, Equatable, Hashable {
        public var item: String
        public var title: String
        public var percent: Double?

        init?(json: JSONValue?) {
            guard let json, let item = LearningScreens.id(json["item"]) else { return nil }
            self.item = item
            title = LearningScreens.text(json["title"]) ?? "an earlier step"
            percent = LearningScreens.number(json["percent"])
        }

        /// "Opens after Fractions check, with at least 70%".
        public var words: String { "Opens after \(title)" + (percent.map { ", with at least \(LearningScreens.figure($0))%" } ?? "") }
    }

    public struct Waiter: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var name: String
        public var score: Double?
    }

    /// Who still waits for a step, and who the teacher let go on (who_waits).
    public struct Waiting: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var waiting: [Waiter]
        public var letOn: [Waiter]

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? true
            reason = LearningScreens.text(json["reason"])
            waiting = Classroom.waiters(json["waiting"])
            letOn = Classroom.waiters(json["let_on"])
        }
    }

    static func waiters(_ json: JSONValue?) -> [Waiter] {
        many(json).compactMap { s in
            guard let id = LearningScreens.id(s["id"]) else { return nil }
            return Waiter(id: id, name: LearningScreens.text(s["name"]) ?? "Student", score: LearningScreens.number(s["score"]))
        }
    }

    /// One thing on a page or a whole unit: exactly one of the two is named.
    static func stepOf(_ item: Item?, _ unit: Unit?) -> [String: JSONValue] {
        ["p_item": SafetyScreens.opt(item?.id), "p_unit": SafetyScreens.opt(item == nil ? unit?.id : nil)]
    }

    public static func waitingArgs(item: Item? = nil, unit: Unit? = nil) -> JSONValue { .object(stepOf(item, unit)) }

    /// The website's "When it opens" form, through set_next_step.
    public static func stepForm(_ p: Page, item: Item? = nil, unit: Unit? = nil) -> Form {
        let now = item?.after ?? (item == nil ? unit?.after : nil)
        let title = item?.title ?? unit?.title ?? ""
        let before = (p.top + p.units.flatMap(\.items)).filter { i in
            i.kind != "heading" && i.id != item?.id && !(item == nil && i.unit != nil && i.unit == unit?.id)
        }
        return Form("When \(title) opens", intro: "Students see its title and what opens it. Work already started stays open.", fields: [
            Field("a", "Opens after", .choice(before.map { i in
                let place = i.unit.flatMap { u in p.units.first { $0.id == u }?.title }
                return Option(i.id, place.map { "\(i.title) (\($0))" } ?? i.title)
            }), help: "None opens it right away.", value: now?.item),
            Field("p", "Score needed, in percent", .number,
                  help: "Only for work with points. Leave it empty to open it when the work is turned in. A score counts once the student can see the grade.",
                  value: now?.percent.map { LearningScreens.figure($0) }),
        ], steps: { v in
            let after = LearningScreens.answer(v, "a")
            var percent: JSONValue = .null
            if after != nil, let typed = LearningScreens.answer(v, "p") {
                guard let n = LearningScreens.amount(typed), n >= 1, n <= 100 else { return nil }
                // A page or a material has no score to ask for
                if (before.first { $0.id == after }?.work?.points ?? 0) > 0 { percent = .number(n) }
            }
            var args = stepOf(item, unit)
            args["p_after"] = SafetyScreens.opt(after)
            args["p_percent"] = percent
            return [Step(.set_next_step, .object(args))]
        })
    }

    public static func letOnStep(_ after: String, student: String, _ yes: Bool) -> Step {
        Step(.let_student_on, .object(["p_item": .string(after), "p_student": .string(student), "p_yes": .bool(yes)]))
    }

    // MARK: Who gets it

    /// Everyone, or the students chosen. An empty choice is not a choice.
    public static func whoStep(_ assignment: String, only chosen: Set<String>?, of students: [LearningScreens.Student]) -> Step? {
        if let chosen, chosen.isEmpty { return nil }
        let ids: JSONValue = chosen.map { c in .array(students.filter { c.contains($0.id) }.map { .string($0.id) }) } ?? .null
        return Step(.set_assignment_students, .object(["p_assignment": .string(assignment), "p_students": ids]))
    }

    public static let whoHelp = "The others never see it. It is never missing for them and never counts in their average. Nobody is told who else has it."

    // MARK: A voice comment

    /// Three minutes, as the server allows.
    public static let voiceMost = 180
    public static let voiceHelp = "Up to 3 minutes. It is kept with the student's work, and the student and family hear it when they see the grade. Nothing writes it down for you, so say the main point in a line for anyone who can't listen."

    public static func voicePlaceArgs(assignment: String, student: String, ext: String, sha256: String, bytes: Int) -> JSONValue {
        .object(["p_assignment": .string(assignment), "p_student": .string(student), "p_ext": .string(ext), "p_sha256": .string(sha256), "p_bytes": .number(Double(bytes))])
    }

    public static func voiceArgs(assignment: String, student: String, path: String, bytes: Int, seconds: Int, words: String, file: String?) -> JSONValue {
        .object(["p_assignment": .string(assignment), "p_student": .string(student), "p_path": .string(path), "p_bytes": .number(Double(bytes)),
                 "p_seconds": .number(Double(min(max(seconds, 1), voiceMost))), "p_body": .string(words), "p_file": SafetyScreens.opt(file),
                 "p_page": file == nil ? .null : .number(1), "p_x": .null, "p_y": .null])
    }

    // MARK: Drawing on a page

    public struct Spot: Sendable, Equatable, Hashable {
        public var x: Double
        public var y: Double

        public init(_ x: Double, _ y: Double) {
            self.x = x
            self.y = y
        }

        func away(_ o: Spot) -> Double { ((x - o.x) * (x - o.x) + (y - o.y) * (y - o.y)).squareRoot() }
        /// To the page, and to four places, as the website keeps it.
        var kept: Spot { Spot((min(max(x, 0), 1) * 10000).rounded() / 10000, (min(max(y, 0), 1) * 10000).rounded() / 10000) }
    }

    /// One line of a pen or a highlighter. Every number is a part of the page from 0 to 1, so it lands in the same place on a
    /// phone and on a wall screen.
    public struct Stroke: Sendable, Equatable, Hashable {
        public static let colors = ["red", "blue", "green", "black", "yellow", "pink"]

        public var light: Bool
        public var color: String
        public var width: Double
        public var points: [Spot]

        public init(light: Bool = false, color: String = "red", width: Double? = nil, points: [Spot] = []) {
            self.light = light
            self.color = color
            self.width = width ?? (light ? 0.032 : 0.005)
            self.points = points
        }

        init?(json: JSONValue) {
            let n = Classroom.many(json["p"]).compactMap(\.number)
            guard n.count >= 2 else { return nil }
            self.init(light: json["t"]?.string == "light", color: json["c"]?.string ?? "red", width: json["w"]?.number,
                      points: stride(from: 0, to: n.count - 1, by: 2).map { Spot(n[$0], n[$0 + 1]) })
        }

        /// Fewer points, the same line, as the website thins it.
        public var thin: Stroke {
            var out: [Spot] = []
            for p in points.map(\.kept) {
                if let last = out.last, p.away(last) <= 0.002 { continue }
                out.append(p)
            }
            var s = self
            s.points = Array(out.prefix(3000))
            return s
        }

        public var asked: JSONValue {
            .object(["t": .string(light ? "light" : "pen"), "c": .string(color), "w": .number(width), "p": .array(points.flatMap { [.number($0.x), .number($0.y)] })])
        }

        /// Whether an eraser at this spot touches it.
        public func touches(_ at: Spot, reach: Double = 0.018) -> Bool {
            for (i, a) in points.enumerated() {
                let b = i + 1 < points.count ? points[i + 1] : a
                let dx = b.x - a.x, dy = b.y - a.y, length = dx * dx + dy * dy
                let along = length > 0 ? min(1, max(0, ((at.x - a.x) * dx + (at.y - a.y) * dy) / length)) : 0
                if at.away(Spot(a.x + along * dx, a.y + along * dy)) < reach + width / 2 { return true }
            }
            return false
        }
    }

    /// Everything drawn on one page of one file.
    public struct InkPage: Sendable, Equatable, Hashable {
        public var file: String
        public var page: Int
        public var strokes: [Stroke]

        init?(json: JSONValue) {
            guard let file = LearningScreens.id(json["file"]) else { return nil }
            self.file = file
            page = max(1, LearningScreens.int(json["page"]))
            strokes = Classroom.many(json["strokes"]).compactMap { Stroke(json: $0) }
        }
    }

    public static let strokesMost = 500

    public static func inkStep(assignment: String, student: String, file: String, page: Int, strokes: [Stroke]) -> Step {
        Step(.save_work_marks, .object(["p_assignment": .string(assignment), "p_student": .string(student), "p_file": .string(file),
                                        "p_page": .number(Double(page)), "p_strokes": .array(strokes.map(\.asked))]))
    }

    // MARK: Lateness

    public static func waiveStep(_ assignment: String, _ student: String, _ yes: Bool) -> Step {
        Step(.waive_late, .object(["p_assignment": .string(assignment), "p_student": .string(student), "p_waive": .bool(yes)]))
    }

    /// ", after 10% off for lateness", or "".
    static func offWords(_ percent: Double?) -> String {
        guard let percent, percent > 0 else { return "" }
        return ", after \(LearningScreens.figure(percent))% off for lateness"
    }
}

extension LearningScreens {
    /// How many of the lowest scores each category leaves out, through set_drop_lowest: one call for each that changed.
    public static func dropForm(_ g: Gradebook) -> Form {
        let own = g.categories.filter { $0.id != nil }
        return Form("Lowest scores", intro: "How many of each student's lowest scores don't count. Work you haven't graded and excused work are never what is left out, and one score in each category always counts.",
                    fields: own.enumerated().map { i, c in
                        Field("c\(i)", "\(c.name) (\(figure(c.weight))%)", .choice((1...10).map { Option(String($0), "Leave out the lowest \($0)") }), help: "None counts every score.",
                              value: c.drop > 0 ? String(c.drop) : nil)
                    },
                    steps: { v in
                        let changed = own.enumerated().compactMap { i, c -> Step? in
                            let n = Int(answer(v, "c\(i)") ?? "0") ?? 0
                            guard n != c.drop, let id = c.id else { return nil }
                            return Step(.set_drop_lowest, .object(["p_category": .string(id), "p_drop": .number(Double(n))]))
                        }
                        return changed.isEmpty ? nil : changed
                    })
    }
}
