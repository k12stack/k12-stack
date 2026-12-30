import XCTest
@testable import K12StackCore

/// Payroll on the phone (Payroll 0272): the Payroll screen, a pay run's card, Payroll setup and one person, all to
/// read, and the Stacks list that opens them. Payroll's steps stay on the website.
final class PayrollTests: XCTestCase {
    private func json(_ text: String) -> JSONValue { try! JSONValue.parse(Data(text.utf8)) }

    func testThePayrollScreenReadsRunsAdjustmentsAndWhatMustBeInPlace() {
        let home = PayrollHome(json: json(#"""
        {"allowed": true, "manager": true, "may_draft": true,
         "overview": {"allowed": true, "people": 16, "no_group": 1, "runs_open": 1, "blocking": 0, "tax_loaded": true, "trs_loaded": false,
                      "social_security": "not_participating", "release_enabled": false, "demo": true, "cutover": null},
         "groups": [{"id": "MONTHLY", "name": "Monthly salaried", "frequency": "monthly", "pay_type": "Salaried", "people": 16}],
         "runs": [{"id": "PR-101", "group": "MONTHLY", "pay_date": "2026-12-31", "kind": "regular", "status": "Submitted",
                   "gross": "$54,687.82", "net": "$45,777.45", "people": 16,
                   "next": {"code": "approve", "step": "A Manager in Payroll approves it.", "text": "A Manager in Payroll approves it.", "mine": true, "who": "You", "blocking": 0}},
                  {"id": "PR-100", "group": "MONTHLY", "pay_date": "2026-11-30", "status": "Released", "gross": "$1.00", "net": "$1.00", "people": 1,
                   "next": {"code": "done", "step": "Released Nov 30.", "mine": false, "who": "", "blocking": 0}}],
         "adjustments": [{"id": "a-1", "person": "Demo HR Director", "amount": "$250.00", "note": "Stipend", "status": "Pending",
                          "entered_by": "Sam Ortiz", "approved_by": null, "paid_run": null, "may_approve": true}],
         "paychecks": [], "rates": [{"kind": "trs", "covers": "2026-27", "status": "published", "publisher": "TRS of Texas", "document": "Rates", "checked": "2026-12-01"}],
         "people": []}
        """#))
        XCTAssertTrue(home.allowed)
        XCTAssertEqual(home.peoplePaid, 16)
        XCTAssertEqual(home.openRunRows.map(\.id), ["PR-101"])
        XCTAssertEqual(home.openRunRows.first?.detail, "Dec 31, 2026 · 16 people · Net $45,777.45")
        XCTAssertTrue(home.openRunRows.first?.mine ?? false)
        XCTAssertEqual(home.pendingAdjustments.map(\.person), ["Demo HR Director"])
        XCTAssertEqual(home.ready.filter { !$0.ok }.count, 2, "TRS rates and the cut-over are not in place")
        XCTAssertEqual(home.rates.first?.name, "TRS contributions, 2026-27")
    }

    func testSomeoneOutsidePayrollGetsNothing() {
        let home = PayrollHome(json: json(#"{"allowed": false, "reason": "Payroll staff and the chief over Payroll see Payroll."}"#))
        XCTAssertFalse(home.allowed)
        XCTAssertTrue(home.runs.isEmpty)
        XCTAssertEqual(home.reason, "Payroll staff and the chief over Payroll see Payroll.")
    }

    func testAPayRunCardReadsItsChecksPeopleAndWhoIsOnFirst() throws {
        let card = PayRunCard(json: json(#"""
        {"allowed": true,
         "run": {"id": "PR-101", "status": "Submitted", "people": 1},
         "next": {"code": "approve", "step": "A Manager in Payroll approves it.", "text": "A Manager in Payroll approves it.", "mine": false, "who": "Riley Chen, Payroll Manager", "blocking": 1},
         "review": {"facts": [["Pay run", "PR-101"], ["Net", "$45,777.45"]],
                    "rec": {"tone": "bad", "verdict": "Pause and confirm", "summary": "1 of 4 checks stopped.",
                            "reasons": [{"name": "Exceptions", "ok": false, "text": "1 blocking exception must be cleared.", "fix": "Rebuild the draft."}]}},
         "exceptions": [{"person": "Demo Teacher", "kind": "order", "blocking": true, "message": "A withholding order is in effect."},
                        {"person": "The whole run", "kind": "note", "blocking": false, "message": "Check the new hires."}],
         "people": [{"id": "p-1", "name": "Demo Teacher", "gross": "$5,000.00", "net": "$4,100.00",
                     "lines": [{"code": "REG", "kind": "earning", "amount": "$5,000.00", "explanation": "From HR's pay rate"}]}],
         "sources": [{"publisher": "IRS", "document": "Publication 15-T"}], "paychecks": []}
        """#), run: "PR-101")
        XCTAssertTrue(card.allowed)
        XCTAssertEqual(card.blockingCount, 1)
        XCTAssertEqual(card.review.card?.tone, "bad")
        XCTAssertEqual(card.next?.who, "Riley Chen, Payroll Manager")
        XCTAssertEqual(card.people.first?.lines.first?.explanation, "From HR's pay rate")
        XCTAssertEqual(card.sources, ["IRS, Publication 15-T"])
        XCTAssertEqual(PayRunCard.kindWord("employer"), "Paid by the district")
    }

    func testPayrollSetupAndOnePerson() {
        let setup = PayrollSetup(json: json(#"""
        {"allowed": true, "people": [{"id": "p-1", "name": "Demo Teacher", "group": null, "pay": "$5,000.00 × 12", "trs": null, "status": "Active", "deductions": ["HEALTH"]}],
         "groups": [{"id": "MONTHLY", "name": "Monthly salaried", "frequency": "monthly", "pay_type": "Salaried"}],
         "earnings": [{"code": "REG", "name": "Regular pay", "federal": true, "trs": true}],
         "deductions": [{"code": "HEALTH", "name": "Health plan", "side": "employee", "limit": null},
                        {"code": "403B", "name": "403(b)", "side": "employee", "limit": null, "federal": true, "medicare": false, "trs": false}]}
        """#))
        XCTAssertEqual(setup.people.first?.deductions, ["HEALTH"])
        XCTAssertEqual(PayrollSetup.flag(setup.people.first?.trs), "Pause and confirm")
        XCTAssertEqual(setup.groups.first?.detail, "monthly · Salaried")
        XCTAssertEqual(setup.deductions.first?.detail, "Paid by the employee · Lowers income tax: Not answered · Lowers Social Security and Medicare: Not answered · Lowers TRS: Not answered")
        XCTAssertEqual(setup.deductions.last?.detail, "Paid by the employee · Lowers income tax: Yes · Lowers Social Security and Medicare: No · Lowers TRS: No")

        let person = PayrollPerson(json: json(#"""
        {"allowed": true, "person": {"name": "Demo Teacher", "group": "MONTHLY", "pay": "$5,000.00 × 12", "trs": true, "status": "Active"},
         "deductions": [{"code": "HEALTH", "amount": "$120.00", "starts": "2026-09-01", "ends": null}],
         "deposit": {"bank": "Sample Bank", "last4": "1234", "effective": "2026-09-01"}}
        """#))
        XCTAssertEqual(person.deductions, ["HEALTH $120.00 from Sep 1, 2026"])
        XCTAssertNil(person.orders, "Withholding orders are for Managers in Payroll only")
        XCTAssertEqual(person.facts.dropLast().last?.1, "Sample Bank, account ending 1234")
        XCTAssertEqual(person.facts.last?.1, "None on file, so tax is withheld as Single")

        let ordered = PayrollPerson(json: json(#"""
        {"allowed": true, "person": {"name": "Demo Teacher"}, "w4": {"form_year": "2027", "effective": "2027-01-15"}, "orders_stop": "Orders are off here.",
         "orders": [{"kind": "Child support", "payee": "State unit", "amount": "$250.00"}]}
        """#))
        XCTAssertEqual(ordered.facts.last?.1, "2027 form, used from Jan 15, 2027")
        XCTAssertEqual(ordered.orders, ["Child support to State unit, $250.00 a check"])
        XCTAssertEqual(ordered.ordersNote, "Orders are off here.")
    }

    func testTheStacksListGroupsScreensByStackAndNamesItAsTheWebsiteDoes() {
        let areas = AppArea.list(json(#"""
        [{"area": "Payroll", "screens": [{"stack": "business_office", "screen": "Payroll", "title": "Payroll", "symbol": "dollarsign.circle"},
                                         {"stack": "business_office", "screen": "Pay runs", "title": "Pay runs", "symbol": "list.bullet.rectangle"}]},
         {"area": "Business and Finance", "screens": [{"stack": "business_office", "screen": "Settings", "title": "Settings"},
                                                      {"stack": "business_office", "screen": "Budget", "title": "Budget"}]},
         {"area": "Maintenance", "screens": [{"stack": "work_orders", "screen": "Parts", "title": "Parts"}]},
         {"area": "Library", "screens": [{"stack": "library", "screen": "Overview", "title": "Overview"}]},
         {"area": "Empty", "screens": []}]
        """#))
        // Payroll is part of Business and Finance; a stack the app doesn't know yet keeps the server's name.
        XCTAssertEqual(areas.map(\.name), ["Business and Finance", "Library", "Work Order"])
        // Every screen is there once, with the stack's Settings after its work.
        XCTAssertEqual(areas.first?.screens.map(\.id), ["business_office/Payroll", "business_office/Pay runs",
                                                        "business_office/Budget", "business_office/Settings"])
    }

    func testPayrollStepsSayTheyAreOnTheWebsite() {
        XCTAssertEqual(OnTheWebsite.reason(for: "payroll.runs"), OnTheWebsite.payroll)
        XCTAssertEqual(OnTheWebsite.reason(for: "payroll.adjustments"), OnTheWebsite.payroll)
        XCTAssertNotNil(OnTheWebsite.reason(for: "transportation.reports"))
        XCTAssertNil(OnTheWebsite.reason(for: "technology.tickets"))
        XCTAssertEqual(ToDoReview.action(for: WorkItem(source: "payroll.runs", stack: "payroll", key: "Approve:PR-101", title: "", detail: "", due: nil, link: nil)), .web)
        XCTAssertEqual(PlainDay.words("2026-12-31"), "Dec 31, 2026")
        XCTAssertEqual(PlainDay.words("soon"), "soon")
    }
}
