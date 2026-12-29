import XCTest
@testable import K12StackCore

/// Devices, books and materials checked out to students (0378): what the server's answers become on the phone, who the
/// next scan goes to, and the arguments each form sends.
final class StudentCheckoutTests: XCTestCase {
    private func json(_ text: String) -> JSONValue { try! JSONValue.parse(Data(text.utf8)) }

    private func step(_ form: HRScreens.Form, _ values: [String: String]) -> SafetyScreens.Step? {
        var all = SafetyScreens.values(form.fields)
        for (k, v) in values { all[k] = v }
        return form.calls(all)?.first
    }

    private var overview: StudentCheckout.Overview {
        StudentCheckout.Overview(json: json(#"""
        {"allowed": true, "can_setup": false, "campus": "c1", "campus_name": "Riverbend Elementary", "campuses": [{"id": "c1", "name": "Riverbend Elementary"}], "today": "2026-12-23",
         "accessories": ["Charger", "Case"], "conditions": ["New", "Good", "Worn", "Damaged"], "totals": {"out": 2, "students": 2, "overdue": 1, "leaving": 1},
         "items": [{"id": "k1", "what": "Device", "code": "CB-0501", "name": "Chromebook 0501", "qty": 1, "accessories": ["Charger", "Case"], "out_on": "2026-09-24", "due_on": "2026-12-17", "overdue": true, "losses": [],
                    "not_back": [], "student": "s1", "student_name": "Abel Meyer", "leaving": false},
                   {"id": "k2", "what": "Material", "code": "MT-CALC", "name": "Classroom calculator", "qty": 3, "accessories": [], "out_on": "2026-09-24", "due_on": null, "overdue": false, "losses": [],
                    "not_back": [], "student": "s2", "student_name": "Theo Marsh", "leaving": true}],
         "returns": [{"id": "r1", "student": "s2", "name": "Theo Marsh", "grade": "3", "left_on": "2026-12-21", "items": 1}],
         "losses": [{"id": "l1", "kind": "Lost", "label": "Book, not returned", "amount": 42.5, "recorded_on": "2026-12-20", "student": "s1", "student_name": "Abel Meyer", "code": "BK-0301-0004", "name": "Grade 3 mathematics"}],
         "prices": [{"id": "p1", "name": "Charger", "amount": 30}], "classes": [{"id": "x1", "name": "Reading, Grade 3, 2"}],
         "counts": [{"id": "n1", "kind": "Devices", "status": "Open", "started_on": "2026-12-22", "started_by": "Ray Thompson", "closed_on": null, "closed_by": null, "scanned": 11}]}
        """#))
    }

    func testTheOverviewSaysWhoToCollectFromFirst() {
        let o = overview
        XCTAssertEqual(o.nextWords, "1 student has left and still has items.")
        XCTAssertEqual(o.items.first?.dueWords, "Was due Dec 17, 2026")
        XCTAssertEqual(o.items.first?.line, "CB-0501 · with Charger, Case")
        XCTAssertEqual(o.items.last?.title, "Classroom calculator × 3")
        XCTAssertEqual(o.losses.first?.amountWords, "Proposed: $42.50, Book, not returned")
        XCTAssertEqual(o.prices.first?.label, "Charger: $30.00")
        XCTAssertEqual(o.countKinds.map(\.value), ["Books and materials"])
    }

    func testADamageRecordOpensARepairTicketOnce() {
        let o = StudentCheckout.Overview(json: json(#"{"allowed": true, "losses": [{"id": "l1", "kind": "Damaged", "name": "Chromebook", "code": "CB-1", "student_name": "Abel Meyer", "ticket": null, "may_repair": true}, {"id": "l2", "kind": "Damaged", "name": "Chromebook", "code": "CB-2", "student_name": "Abel Meyer", "ticket": "IT-7", "may_repair": false}]}"#))
        XCTAssertEqual(o.losses.map(\.mayRepair), [true, false])
        XCTAssertEqual(o.losses.last?.ticket, "IT-7")
        XCTAssertFalse(StudentCheckout.repairForm(o.losses[0]).intro?.contains("Abel") ?? false)
    }

    func testAPersonWithNoCampusIsToldWhy() {
        let o = StudentCheckout.Overview(json: json(#"{"allowed": true, "can_setup": false, "campus": null, "campuses": [], "totals": {"out": 0}, "items": [], "returns": [], "losses": [], "counts": []}"#))
        XCTAssertNil(o.campus)
        XCTAssertTrue(o.nextWords.hasPrefix("No campus is named for you yet"))
    }

    func testAClassTakesOneScanEachInTurn() {
        let kids = StudentCheckout.students(json(#"{"allowed": true, "students": [{"id": "s1", "name": "Bennett, Rhys", "number": "S-1", "grade": "3", "has": 0}, {"id": "s2", "name": "Meyer, Abel", "number": "S-2", "grade": "3", "has": 1}, {"id": "s3", "name": "Wright, Hugo", "number": "S-3", "grade": "3", "has": 0}]}"#))
        var b = StudentCheckout.Basket()
        XCTAssertEqual(b.add("CB-1"), "Choose a student or a class first.")
        b.choose(classOf: kids)
        XCTAssertEqual(b.next?.id, "s1")
        XCTAssertNil(b.add(" CB-1 ", accessories: ["Charger"]))
        XCTAssertEqual(b.next?.id, "s2")
        XCTAssertEqual(b.add("cb-1"), "cb-1 is already in the list.")
        b.skip()
        XCTAssertEqual(b.next?.id, "s3")
        XCTAssertNil(b.add("CB-3"))
        XCTAssertEqual(b.add("CB-4"), "Every student in the class has an item.")
        let args = b.args(campus: "c1", due: nil)
        XCTAssertEqual(args["p_due"]?.isNull, true)
        XCTAssertEqual(args["p_lines"]?.array?.first?["code"]?.string, "CB-1")
        XCTAssertEqual(args["p_lines"]?.array?.last?["student"]?.string, "s3")
        b.keepRefused(StudentCheckout.outcomes(json(#"{"allowed": true, "done": 1, "results": [{"ok": true, "code": "CB-1"}, {"ok": false, "code": "CB-3", "reason": "It is listed as lost."}]}"#)))
        XCTAssertEqual(b.lines.map(\.code), ["CB-3"])
    }

    func testAWholeClassTakesOneOfATitleKeptByCount() {
        let kids = StudentCheckout.students(json(#"{"allowed": true, "students": [{"id": "s1", "name": "Bennett, Rhys"}, {"id": "s2", "name": "Meyer, Abel"}]}"#))
        var b = StudentCheckout.Basket()
        XCTAssertEqual(b.addToEveryoneLeft("BK-0302"), "Choose a class first.")
        b.choose(classOf: kids)
        XCTAssertNil(b.addToEveryoneLeft("BK-0302"))
        XCTAssertEqual(b.lines.map(\.student), ["s1", "s2"])
        XCTAssertNil(b.next)
    }

    func testOneStudentTakesEveryScan() {
        var b = StudentCheckout.Basket()
        b.choose(StudentCheckout.Student(id: "s1", name: "Bennett, Rhys", number: "S-1", grade: "3", has: 0))
        XCTAssertNil(b.add("CB-1"))
        XCTAssertNil(b.add("MT-CALC", quantity: 3))
        XCTAssertEqual(b.lines.count, 2)
        XCTAssertEqual(b.args(campus: "c1", due: "2027-05-28")["p_lines"]?.array?.last?["qty"]?.number, 3)
    }

    func testCheckingInSaysWhatDidNotComeBack() {
        let o = overview
        guard let first = o.items.first, let last = o.items.last else { return XCTFail("the items do not read") }
        let one = step(StudentCheckout.checkInForm(first, campus: "c1", conditions: o.conditions), ["a1": "No"])
        XCTAssertEqual(one?.call, .check_in)
        XCTAssertEqual(one?.args["p_lines"]?.array?.first?["accessories"]?.array?.compactMap(\.string), ["Charger"])
        let many = step(StudentCheckout.checkInForm(last, campus: "c1", conditions: o.conditions), ["qty": "2"])
        XCTAssertEqual(many?.args["p_lines"]?.array?.first?["qty"]?.number, 2)
        let said = StudentCheckout.outcomes(json(#"{"results": [{"ok": true, "code": "CB-1", "belongs_to": "Founders High", "not_back": ["Case"]}]}"#))
        XCTAssertEqual(said.first?.words, "Done. Belongs to Founders High. Send it back there. Not back: Case")
        let found = StudentCheckout.Found(json: json(#"{"allowed": true, "found": true, "code": "CB-1", "name": "Chromebook", "holder": "Abel Meyer", "accessories": ["Case"]}"#), code: "cb-1")
        XCTAssertEqual(found.line.name, "Chromebook, from Abel Meyer")
        XCTAssertNil(found.line.student)
    }

    func testALossSendsAPriceFromTheListAndSaysNothingIsCharged() {
        let form = StudentCheckout.lossForm(checkout: "k1", code: "CB-1", prices: overview.prices, damageOnly: false)
        XCTAssertNil(step(form, [:]))
        let s = step(form, ["kind": "Lost", "price": "p1"])
        XCTAssertEqual(s?.call, .record_item_loss)
        XCTAssertEqual(s?.args["p_price"]?.string, "p1")
        XCTAssertEqual(form.done(json(#"{"allowed": true, "amount": 30}"#)), "Recorded. Proposed amount $30.00. Nothing is charged.")
    }

    func testACountIsClosedBySomeoneElse() {
        let c = StudentCheckout.Count(json: json(#"""
        {"allowed": true, "id": "n1", "kind": "Books and materials", "status": "Open", "campus_name": "Riverbend", "started_on": "2026-12-22", "started_by": "Ray Thompson", "can_close": false, "counted_by_me": true,
         "rows": [{"code": "MT-CALC", "name": "Calculator", "result": "Short", "seen": true, "qty": 20, "expected": 24}, {"code": "BK-1", "name": "Math", "result": "With a student", "seen": false, "qty": 0, "expected": null}],
         "totals": [{"result": "Short", "n": 1}, {"result": "With a student", "n": 1}]}
        """#))
        XCTAssertTrue(c.isOpen && c.countedByMe && !c.canClose)
        XCTAssertEqual(c.lines.first?.words, "Short. Counted 20, 24 on the list")
        XCTAssertEqual(c.lines.last?.words, "With a student")
        XCTAssertEqual(StudentCheckout.countSaid(json(#"{"allowed": true, "results": [{"code": "CB-1", "ok": true, "result": "Here"}]}"#)), "CB-1: Here")
        XCTAssertEqual(StudentCheckout.countArgs("n1", code: "MT-CALC", quantity: 20)["p_lines"]?.array?.first?["qty"]?.number, 20)
    }

    func testTheListsSendTagsOrACount() {
        let l = StudentCheckout.Lists(json: json(#"""
        {"allowed": true, "can_setup": true, "campuses": [{"id": "c1", "name": "Riverbend"}],
         "titles": [{"id": "t1", "code": "BK-0301", "name": "Math", "kind": "Book", "numbered": true, "active": true, "stock": [{"campus": "c1", "name": "Riverbend", "have": 15, "out": 9}]},
                    {"id": "t2", "code": "MT-CALC", "name": "Calculator", "kind": "Material", "numbered": false, "active": true, "stock": []}],
         "prices": [{"id": "p1", "label": "Book, not returned", "amount": 42.5, "active": true, "title": "Math"}],
         "people": [{"id": "w1", "name": "Demo Technician", "me": false, "campuses": [{"id": "c1", "name": "Riverbend"}]}, {"id": "w2", "name": "Demo Director", "me": true, "campuses": []}]}
        """#))
        XCTAssertEqual(l.titles.first?.stock, ["Riverbend: 15, 9 out"])
        XCTAssertEqual(l.prices.first?.line, "$42.50 · Math only")
        XCTAssertEqual(l.people.last?.line, "None: sees no students")
        let tags = step(StudentCheckout.copiesForm(l.titles[0], campuses: l.campuses), ["campus": "c1", "tags": "A-1\nA-2, A-3"])
        XCTAssertEqual(tags?.args["p_tags"]?.array?.compactMap(\.string), ["A-1", "A-2", "A-3"])
        XCTAssertEqual(tags?.args["p_qty"]?.isNull, true)
        XCTAssertEqual(step(StudentCheckout.copiesForm(l.titles[1], campuses: l.campuses), ["campus": "c1", "qty": "24"])?.args["p_qty"]?.number, 24)
        XCTAssertEqual(step(StudentCheckout.priceForm(l.prices[0], titles: l.titles), [:])?.args["p_title"]?.string, "t1")
        XCTAssertEqual(step(StudentCheckout.titleForm(l.titles[1]), [:])?.args["p_numbered"]?.bool, false)
        XCTAssertEqual(step(StudentCheckout.dropCampusForm(l.people[0], l.campuses[0]), [:])?.args["p_on"]?.bool, false)
    }
}
