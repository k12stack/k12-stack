import XCTest
@testable import K12StackCore

/// IT tickets on the phone (Technology 0253): the list, one ticket's card, the arguments for the stack's own
/// functions, and resolving it on the decision card.
final class ITTicketsTests: XCTestCase {
    private func json(_ text: String) -> JSONValue { try! JSONValue.parse(Data(text.utf8)) }

    private var card: ITTicketCard {
        ITTicketCard(json: json(#"""
        {"allowed": true, "id": "IT-1843", "title": "IDF 2 patching after rack cleanup", "detail": "Patch panel B",
         "room": "IDF 2", "category": "Network", "priority": "Medium", "status": "In progress", "requester": "IT Director",
         "note": "", "resolution": "", "due_at": "2026-12-17T15:00:00.123456+00:00", "sla": "At risk",
         "campus": {"key": "FHS", "name": "Founders High (demo)", "lat": 29.6, "lng": -95.6},
         "device": null, "assigned_to": "p-1", "assignee": "Demo Network Administrator", "mine": true,
         "next": {"who": "You", "mine": true, "text": "You're working it. When it's fixed, resolve it with a note saying what fixed it."},
         "cost": {"minutes": 45, "labor": 24, "supplies": 6.5},
         "time": [{"who": "Demo Network Administrator", "mine": true, "started_at": "2026-12-17T14:00:00+00:00", "minutes": null, "running": true, "note": ""}],
         "timer_running": true,
         "supplies": [{"name": "Cat6 patch cable, 3 ft", "qty": 2, "cost": 6.5, "who": "Demo Network Administrator", "at": "2026-12-17T14:10:00+00:00"}],
         "stock": [{"item": "CAT6-3", "name": "Cat6 patch cable, 3 ft", "on_hand": 40}],
         "statuses": ["New", "Assigned", "In progress", "Waiting on parts", "Waiting on requester", "Resolved"],
         "priorities": [], "may_work": true, "may_close": true, "may_assign": false, "may_use_supplies": true,
         "may_take": false, "my_id": "p-1", "team": [], "recommendation": null}
        """#))
    }

    func testTheCardReadsTheTicketWhoIsOnFirstAndWhatThePersonMayDo() throws {
        let read = card
        let ticket = try XCTUnwrap(read.ticket)
        XCTAssertEqual(ticket.id, "IT-1843")
        XCTAssertEqual(ticket.place, "Founders High (demo), IDF 2")
        XCTAssertEqual(ticket.deadline, "Due soon")
        XCTAssertEqual(ticket.tone, "warn")
        XCTAssertNotNil(ticket.dueAt, "Postgres's long fractions still read as a date")
        XCTAssertTrue(ticket.mine)
        XCTAssertEqual(read.next?.mine, true)
        XCTAssertTrue(read.timerRunning)
        XCTAssertEqual(read.jobCost, 30.5)
        XCTAssertEqual(read.supplies.first?.quantity, 2)
        XCTAssertEqual(read.stock.first?.key, "CAT6-3")
        XCTAssertEqual(read.otherStatuses, ["New", "Assigned", "Waiting on parts", "Waiting on requester"],
                       "Resolved has its own card, and the current status is not offered again")
        XCTAssertTrue(read.mayWork && read.mayClose && read.mayUseSupplies)
        XCTAssertFalse(read.mayAssign)
    }

    /// A ticket waiting on the person who sent it isn't late, whatever its due time says (0826).
    func testAPausedTicketHasNoDueColor() throws {
        let paused = try XCTUnwrap(ITTicket(json: json(#"{"id": "IT-1", "title": "x", "priority": "Medium", "status": "Waiting on requester", "due_at": "2020-01-01T00:00:00Z", "sla": "Paused"}"#)))
        XCTAssertNil(paused.dueStatus())
        XCTAssertEqual(paused.deadline, "Paused until they answer")
        XCTAssertEqual(paused.tone, "ok")
    }

    /// The loaner on a ticket is said in the server's own words (0825), and only to somebody who may act on one.
    func testALoanerIsSaidInTheServersWords() {
        let out = ITTicketCard(json: json(#"{"allowed": true, "id": "IT-1", "title": "x", "status": "New", "loaner": {"words": "CB-9 is out to Pat Lee, and was due back Jan 4, 2027.", "late": true, "out": true, "may_take": true}}"#))
        XCTAssertEqual(out.loanerWords, "CB-9 is out to Pat Lee, and was due back Jan 4, 2027.")
        XCTAssertTrue(out.loanerLate)
        XCTAssertEqual(ITTicketCard(json: json(#"{"allowed": true, "id": "IT-1", "title": "x", "status": "New", "loaner": {"late": false, "may_hand": true}}"#)).loanerWords, "None handed out")
        XCTAssertNil(ITTicketCard(json: json(#"{"allowed": true, "id": "IT-1", "title": "x", "status": "New", "loaner": null}"#)).loanerWords)
    }

    func testARefusedCardHasNoTicket() {
        let read = ITTicketCard(json: json(#"{"allowed": false, "reason": "No ticket IT-9 that you can see."}"#))
        XCTAssertNil(read.ticket)
        XCTAssertEqual(read.reason, "No ticket IT-9 that you can see.")
    }

    func testADispatcherSeesTheRecommendedTechnician() throws {
        let read = ITTicketCard(json: json(#"""
        {"allowed": true, "id": "IT-1001", "title": "Projector", "status": "New", "priority": "High", "assigned_to": null,
         "may_assign": true, "priorities": ["Critical", "High", "Medium", "Low"],
         "team": [{"id": "p-2", "name": "Demo Field Technician", "title": "Technician", "open": 3}],
         "recommendation": {"verdict": "Assign to Demo Field Technician", "person": "p-2", "tone": "ok",
                            "summary": "Assign to Demo Field Technician.", "reasons": [{"ok": true, "text": "Workload: 3 open tickets."}]}}
        """#))
        XCTAssertEqual(read.recommendedPerson, "p-2")
        XCTAssertEqual(read.recommendation?.verdict, "Assign to Demo Field Technician")
        XCTAssertEqual(read.team.first?.open, 3)
        XCTAssertEqual(read.ticket?.assignee, nil)
    }

    func testTheListPutsOpenTicketsFirst() {
        let list = ITTicketList(json: json(#"""
        {"allowed": true, "may_assign": false,
         "mine": [{"id": "IT-2", "title": "Laptop", "status": "Assigned"}, {"id": "IT-1", "title": "Printer", "status": "Resolved"}],
         "waiting": []}
        """#))
        XCTAssertEqual(list.next?.id, "IT-2")
        XCTAssertEqual(list.finished.map(\.id), ["IT-1"])
    }

    func testTheArgumentsAreTheStacksOwn() {
        XCTAssertEqual(ITTicketArgs.resolve("IT-1", note: " Replaced the cable "),
                       .object(["p_id": .string("IT-1"), "p_status": .string("Resolved"), "p_note": .string("Replaced the cable")]))
        XCTAssertEqual(ITTicketArgs.status("IT-1", "Waiting on parts", note: "  "),
                       .object(["p_id": .string("IT-1"), "p_status": .string("Waiting on parts")]), "an empty note is not sent")
        XCTAssertEqual(ITTicketArgs.timer("IT-1"), .object(["p_ticket": .string("IT-1")]))
        XCTAssertEqual(ITTicketArgs.logTime("IT-1", minutes: 30, note: nil),
                       .object(["p_ticket": .string("IT-1"), "p_minutes": .number(30)]))
        XCTAssertEqual(ITTicketArgs.useSupply("IT-1", item: "CAT6-3", quantity: 2),
                       .object(["p_ticket": .string("IT-1"), "p_item_key": .string("CAT6-3"), "p_qty": .number(2)]))
        XCTAssertEqual(ITTicketArgs.assign("IT-1", to: "p-2"), .object(["p_id": .string("IT-1"), "p_assign_to": .string("p-2")]))
    }

    func testResolvingNeedsANoteAndRecommendsResolvingOnceThereIsOne() throws {
        let read = card
        let ticket = try XCTUnwrap(read.ticket)
        let empty = ResolveReview.decision(for: ticket, card: read, note: "")
        XCTAssertNil(empty.option(.approve), "no note, no Resolve")
        XCTAssertEqual(empty.recommended, .decline)
        XCTAssertEqual(ResolveReview.card(for: ticket, card: read, note: "").verdict, "Not ready to resolve")

        let note = "Re-terminated port 14 and patched the AP back in"
        let ready = ResolveReview.decision(for: ticket, card: read, note: note)
        XCTAssertEqual(ready.recommended, .approve)
        XCTAssertEqual(ready.option(.approve)?.call, .update_it_ticket)
        XCTAssertEqual(ready.option(.hold)?.label, "Waiting on parts")
        let check = ResolveReview.card(for: ticket, card: read, note: note)
        XCTAssertEqual(check.verdict, "Ready to resolve")
        XCTAssertTrue(check.reasons.contains { $0.name == "Timer" }, "a running timer is pointed out")
    }

    func testATechnicianWhoMayNotResolveIsToldWhy() throws {
        var read = card
        read.mayClose = false
        let decision = ResolveReview.decision(for: try XCTUnwrap(read.ticket), card: read, note: "Swapped the cable and tested")
        XCTAssertNil(decision.option(.approve))
        XCTAssertEqual(decision.note, "Resolving needs \"Resolve and close tickets\". Your note can still be saved.")
    }

    func testATicketOnTheToDoListOpensOnThePhone() {
        let item = WorkItem(source: "technology.tickets", stack: "technology", key: "IT-1843",
                            title: "IT-1843: IDF 2 patching after rack cleanup", detail: "", due: nil, link: "#/technology/my-work")
        XCTAssertEqual(ToDoReview.action(for: item), .ticket("IT-1843"))
    }
}
