import XCTest
@testable import K12StackCore

/// The same cases as the website's app/tests/everyday.test.mjs, so the phone and the website sort people and find things
/// the same way.
final class EverydayFinderTests: XCTestCase {
    // MARK: Who starts on the everyday order

    private func who(_ title: String, _ level: Int, _ base: [String] = [], more: [String: JSONValue] = [:]) -> JSONValue {
        let roles: [JSONValue] = base.map { (name: String) -> JSONValue in
            .object(["role": .string(name), "base": .string(name)])
        }
        var members: [String: JSONValue] = [
            "person": .object(["id": .string("p"), "title": .string(title), "level": .number(Double(level))]),
            "roles": .array(roles),
            "chief_of": .array([]),
            "architect_until": .null,
        ]
        for (key, value) in more { members[key] = value }
        return .object(members)
    }

    func testPeopleInClassroomsOfficesBusesAndBuildingsAreEverydayStaff() {
        XCTAssertTrue(Everyday.menu)
        let people: [(title: String, level: Int, base: [String])] = [
            ("Teacher, Grade 3", 1, ["Teacher"]),
            ("Instructional Coach", 2, []),
            ("Counselor, Riverbend Elementary", 2, ["Counselor"]),
            ("Administrative Assistant, Riverbend Elementary", 2, ["Administrative Assistant"]),
            ("Attendance Clerk, Riverbend Elementary", 1, ["Attendance Clerk"]),
            ("Lead Custodian", 1, []),
            ("Instructional Aide", 1, ["Instructional Aide"]),
            ("Substitute", 1, ["Substitute"]),
            ("Bus Driver", 1, ["Clerk"]),
            ("HVAC Technician", 2, ["Clerk"]),
            ("Field Technician", 2, ["Specialist"]),
        ]
        for person in people {
            XCTAssertTrue(Everyday.isEveryday(who(person.title, person.level, person.base)), person.title)
        }
    }

    func testSpecialistsAndLeadersKeepTheFullOrder() {
        let people: [(title: String, level: Int, base: [String])] = [
            ("AP Clerk", 2, ["Clerk"]),
            ("HR Specialist", 2, ["Specialist"]),
            ("Custodial Supervisor", 2, ["Manager"]),
            ("Routing Specialist", 2, ["Specialist"]),
            ("Principal, Riverbend Elementary", 3, ["Principal"]),
            ("Assistant Principal, Riverbend Elementary", 3, ["Assistant Principal"]),
            ("Director of Transportation", 3, ["Director"]),
            ("Superintendent", 5, []),
            ("System Architect", 6, []),
            ("Buyer", 2, ["Specialist"]),
            ("Teacher", 1, ["Teacher", "Manager"]),
        ]
        for person in people {
            XCTAssertFalse(Everyday.isEveryday(who(person.title, person.level, person.base)), person.title)
        }
        XCTAssertFalse(Everyday.isEveryday(who("Teacher", 1, ["Teacher"], more: ["chief_of": .array([.string("x")])])))
        XCTAssertFalse(Everyday.isEveryday(who("Teacher", 1, ["Teacher"], more: ["architect_until": .string("2026-12-24T18:00:00Z")])))
        XCTAssertFalse(Everyday.isEveryday(.object([:])))
        XCTAssertFalse(Everyday.isEveryday(.null))
    }

    func testOneSwitchPutsEveryoneOnTheFullOrder() {
        XCTAssertFalse(Everyday.isEveryday(who("Teacher", 1, ["Teacher"]), menu: false))
    }

    func testADistrictsOwnRoleNameCountsAsTheRoleItIsBasedOn() {
        let named = who("Reading Interventionist", 1, more: ["roles": json(#"[{"role": "Interventionist", "base": "Teacher"}]"#)])
        XCTAssertTrue(Everyday.isEveryday(named))
        let older = who("Reading Interventionist", 1, more: ["roles": json(#"[{"role": "Teacher"}]"#)])
        XCTAssertTrue(Everyday.isEveryday(older), "a role with no base is its own")
        let untitled = json(#"{"person": {"id": "p", "level": 1}, "role_label": "Bus Driver", "roles": []}"#)
        XCTAssertTrue(Everyday.isEveryday(untitled))
        XCTAssertFalse(Everyday.isEveryday(json(#"{"person": {"id": "p", "title": "Teacher"}}"#)), "no level is not a low one")
    }

    func testHelpIsOnlyTheScreensThePersonHas() {
        XCTAssertEqual(Everyday.help(in: Self.teacherAreas).map(\.screen), ["My tickets", "How-to guides", "Directory", "Forms", "District policies"])
        XCTAssertEqual(Everyday.help(in: Self.directorAreas).map(\.screen), ["My tickets", "Directory"])
        XCTAssertTrue(Everyday.help(in: []).isEmpty)
    }

    // MARK: Search

    private static func area(_ name: String, _ stack: String, _ screens: [(screen: String, title: String)]) -> AppArea {
        AppArea(name: name, screens: screens.map { (row: (screen: String, title: String)) -> AppArea.Screen in
            AppArea.Screen(stack: stack, screen: row.screen, title: row.title, symbol: "square")
        })
    }

    private static func area(_ name: String, _ stack: String, same screens: [String]) -> AppArea {
        area(name, stack, screens.map { (screen: $0, title: $0) })
    }

    private static let teacherAreas: [AppArea] = [
        area("Elevate", "elevate", [("Overview", "Elevate overview"), ("Visits", "Visits"), ("Growth plan", "Growth plan")]),
        area("Employee", "campus", same: ["My day", "My requests", "My HR", "Absences", "My tickets", "How-to guides", "Directory", "Forms", "District policies"]),
        area("Human Resource", "hr", [("Jobs", "Jobs in our district")]),
        area("Safety and Security", "safety", [("Report a problem", "Report a door or lock")]),
        area("Student Records", "student_records", same: ["Attendance"]),
        area("Teaching and Learning", "learning", same: ["My classes", "Gradebook", "Grade work"]),
    ]

    private static let directorAreas: [AppArea] = [
        area("Employee", "campus", same: ["My day", "My HR", "My tickets", "Directory"]),
        area("Transportation", "transportation", [("Overview", "Transportation overview"), ("Riders", "Riders"), ("Trips", "Trips")]),
    ]

    private static let offers: [Offer] = [
        Offer(kind: .process, key: "people.absence", title: "Request time off"),
        Offer(kind: .process, key: "facilities.request", title: "Report a facilities problem"),
        Offer(kind: .process, key: "technology.request", title: "Get tech help"),
        Offer(kind: .process, key: "transportation.trip", title: "Request a trip"),
    ]

    private let teacher: [EverydayFinder.Entry] = EverydayFinder.index(offers: EverydayFinderTests.offers, areas: EverydayFinderTests.teacherAreas, places: EverydayFinder.Place.allCases)
    private let director: [EverydayFinder.Entry] = EverydayFinder.index(offers: EverydayFinderTests.offers, areas: EverydayFinderTests.directorAreas, places: EverydayFinder.Place.allCases)

    private func top(_ all: [EverydayFinder.Entry], _ text: String) -> [String] {
        EverydayFinder.search(all, text).map(\.id)
    }

    func testSearchKnowsTheWordsPeopleUse() {
        let cases: [(said: String, id: String)] = [
            ("pay stub", "go:pay"), ("paycheck", "go:pay"),
            ("sick days", "ask:people.absence"), ("leave", "ask:people.absence"), ("sub", "ask:people.absence"),
            ("work orders", "ask:facilities.request"), ("my room is cold", "ask:facilities.request"),
            ("tickets", "ask:technology.request"), ("laptop", "ask:technology.request"),
            ("bus", "ask:transportation.trip"), ("field trip", "ask:transportation.trip"),
            ("gradebook", "learning/Gradebook"), ("open gradebook", "learning/Gradebook"), ("directory", "campus/Directory"),
            ("my requests", "go:requests"), ("to do", "go:today"), ("all tools", "go:tools"), ("numbers", "go:numbers"),
            ("policies", "campus/District policies"),
        ]
        for one in cases { XCTAssertEqual(top(teacher, one.said).first, one.id, one.said) }
        XCTAssertEqual(top(teacher, "appraisal"), ["elevate/Growth plan", "elevate/Visits", "elevate/Overview"])
        XCTAssertEqual(top(teacher, "door"), ["ask:facilities.request", "campus/My requests", "safety/Report a problem"])
        XCTAssertEqual(top(teacher, "my requests"), ["go:requests", "campus/My requests", "ask:people.absence"])
        XCTAssertEqual(top(director, "bus"), ["ask:transportation.trip", "transportation/Trips"])
        XCTAssertEqual(top(director, "trips"), ["transportation/Trips", "ask:transportation.trip"])
    }

    func testSearchOffersOnlyWhatTheServerSaysThisPersonHas() {
        let has: Set<String> = Set(Self.teacherAreas.flatMap { $0.screens }.map(\.id))
        for text in ["pay stub", "sub", "work orders", "payment runs", "purchase", "tickets", "bus", "settings", "people", "audit", "vendors", "journal", "network"] {
            let offered: [String] = top(teacher, text) + EverydayFinder.closest(teacher, text).map(\.id)
            for id in offered {
                XCTAssertTrue(id.hasPrefix("ask:") || id.hasPrefix("go:") || has.contains(id), "\(text) offered \(id)")
            }
        }
        XCTAssertFalse(top(teacher, "trips").contains("transportation/Trips"), "a teacher has no Trips screen, so it is not offered")
        let nothingToAsk = EverydayFinder.index(offers: [], areas: Self.teacherAreas)
        XCTAssertFalse(nothingToAsk.contains { $0.id.hasPrefix("ask:") })
        XCTAssertTrue(EverydayFinder.index(offers: [], areas: []).isEmpty)
        let answer = Offer(kind: .answer, key: "technology.request", title: "Something to read")
        XCTAssertTrue(EverydayFinder.index(offers: [answer], areas: []).isEmpty, "an answer is not a request")
    }

    func testATapGoesWhereTheEntrySays() {
        XCTAssertEqual(EverydayFinder.search(teacher, "sub").first?.target, .ask(Self.offers[0]))
        guard case let .screen(pay)? = EverydayFinder.search(teacher, "pay stub").first?.target else { return XCTFail("pay opens a screen") }
        XCTAssertEqual(pay.screen, "My HR")
        XCTAssertEqual(EverydayFinder.search(teacher, "to do").first?.target, .place(.today))
        let named = EverydayFinder.search(teacher, "gradebook").first
        XCTAssertEqual(named?.hint, "Teaching and Learning")
        XCTAssertEqual(named?.isOwnWords, false)
    }

    func testWhenNothingFitsTheClosestAreOffered() {
        XCTAssertTrue(top(teacher, "zzqx").isEmpty)
        XCTAssertEqual(EverydayFinder.closest(teacher, "zzqx").map(\.id), ["ask:people.absence", "ask:facilities.request", "ask:technology.request"])
        XCTAssertEqual(EverydayFinder.closest(teacher, "gradbok").map(\.id), ["learning/Gradebook", "learning/Grade work", "ask:people.absence"])
        XCTAssertEqual(EverydayFinder.closest(teacher, "atendance").first?.id, "student_records/Attendance")
        XCTAssertTrue(top(teacher, "a").isEmpty, "one letter is not a search")
    }

    func testTheListShowsFromTwoLettersAndSaysWhenItIsOnlyClose() {
        XCTAssertNil(EverydayFinder.found(teacher, ""))
        XCTAssertNil(EverydayFinder.found(teacher, " b "))
        XCTAssertEqual(EverydayFinder.found(teacher, "bu")?.isClosest, false)
        XCTAssertNil(EverydayFinder.found(teacher, "zzq"), "three letters may still become a word")
        let near = EverydayFinder.found(teacher, "zzqx")
        XCTAssertEqual(near?.isClosest, true)
        XCTAssertEqual(near?.entries.count, 3)
        XCTAssertLessThanOrEqual(EverydayFinder.found(teacher, "my")?.entries.count ?? 0, 6)
        XCTAssertNil(EverydayFinder.found([], "zzqx"))
    }

    // MARK: Time off asks about a sub at a campus (0740)

    private static let absence: String = """
    {"allowed": true, "items": [{"key": "people.absence", "title": "Request time off", "app": "hr", "say": ["time off", "day off", "sick"],
      "facts": [{"key": "starts", "label": "First day out", "ask": "What is the first day you will be out?", "kind": "date"},
                {"key": "ends", "label": "Last day out", "ask": "What is the last day?", "kind": "date", "optional": true},
                {"key": "leave_type", "label": "Kind of leave", "ask": "Which leave should it use?", "kind": "choice"},
                {"key": "needs_sub", "label": "Sub", "ask": "Do you need a sub?", "kind": "choice"}]}]}
    """

    private static let subChoices: String = #"{"allowed": true, "answer": [{"value": "yes", "label": "Yes, find a sub"}, {"value": "no", "label": "No sub needed"}]}"#

    private func campusServer() -> FakeServer {
        Fixtures.server { function, args in
            if function == .my_processes { return json(EverydayFinderTests.absence) }
            guard function == .process_step, args["p_key"]?.string == "people.absence" else { return nil }
            let facts: JSONValue = args["p_args"]?["facts"] ?? .object([:])
            switch args["p_op"]?.string ?? "" {
            case "choices":
                if args["p_args"]?["fact"]?.string == "needs_sub" { return json(EverydayFinderTests.subChoices) }
                return json(#"{"allowed": true, "answer": [{"value": "LSL", "label": "Local sick leave"}, {"value": "SPL", "label": "State personal leave"}]}"#)
            case "preview":
                return JSONValue.object(["allowed": .bool(true), "answer": .object([
                    "facts": facts, "missing": .array([]),
                    "review": json(#"{"rec": {"verdict": "Ready to send", "tone": "ok", "summary": "Nothing stops this.", "reasons": []}}"#),
                ])])
            default:
                return json(#"{"allowed": true, "id": "AB-1", "status": "Requested"}"#)
            }
        }
    }

    func testTimeOffAsksAboutASubAndSendsTheAnswer() async {
        let server = campusServer()
        let assistant = Fixtures.assistant(server)
        guard case let .ask(first, afterFirst) = await assistant.open(.process, key: "people.absence", said: "I need time off sick tomorrow") else {
            return XCTFail("it asks one more thing")
        }
        XCTAssertEqual(first.fact.key, "needs_sub")
        XCTAssertEqual(first.choices.map(\.label), ["Yes, find a sub", "No sub needed"])
        guard case let .check(card, _, ready) = await assistant.reply("Yes, find a sub", to: afterFirst) else {
            return XCTFail("everything is known")
        }
        XCTAssertTrue(card.lines.contains(CheckLine(label: "Sub", value: "Yes, find a sub")))
        guard case let .sent(result) = await assistant.send(ready) else { return XCTFail("it sends") }
        XCTAssertTrue(result.sent)
        XCTAssertEqual(server.sent("submit").first?["facts"]?["needs_sub"], .string("yes"))
    }

    func testAYesOrNoIsNeverGuessedFromOneWord() async {
        let assistant = Fixtures.assistant(campusServer())
        for said in ["I need a day off sick tomorrow, a sub is needed", "I need to find time off sick tomorrow"] {
            guard case let .ask(question, _) = await assistant.open(.process, key: "people.absence", said: said) else {
                return XCTFail("it asks about the sub: \(said)")
            }
            XCTAssertEqual(question.fact.key, "needs_sub", said)
        }
        let choices: [Choice] = Choice.list(from: json(Self.subChoices)["answer"])
        let fact = Fact(key: "needs_sub", label: "Sub", ask: "Do you need a sub?", kind: .choice)
        let cases: [(said: String, value: String?)] = [
            ("yes", "yes"), ("Yes please", "yes"), ("Yes, find a sub", "yes"), ("sí", "yes"),
            ("no", "no"), ("No thanks", "no"), ("No sub needed.", "no"), ("nope", "no"),
            ("a sub is needed", nil), ("maybe", nil), ("not sure", nil),
        ]
        for one in cases {
            XCTAssertEqual(Understand.accept(one.said, for: fact, choices: choices)?.string, one.value, one.said)
        }
    }
}
