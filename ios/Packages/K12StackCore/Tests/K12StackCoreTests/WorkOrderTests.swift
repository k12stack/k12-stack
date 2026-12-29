import Foundation
import XCTest
@testable import K12StackCore

/// The native work order screens: what the phone reads from my_work_orders and work_order_card (0227),
/// and what it sends back to the facilities stack's own functions.
final class WorkOrderTests: XCTestCase {
    /// Shaped like my_work_orders() for the demo HVAC technician.
    static let list = ##"""
    {"allowed": true, "may_assign": false,
     "mine": [
       {"id": "WO-1047", "sla": "Breached", "kind": "Corrective", "mine": true, "note": "Waiting on roofing PO", "room": "Gym",
        "asset": {"key": "ROOF-G", "name": "Gym roof, modified bitumen"}, "title": "Roof leak in gym",
        "campus": {"key": "CCE", "lat": 29.5701, "lng": -95.6022, "name": "Cypress Creek Elementary (demo)"},
        "detail": "Water on the court after rain", "due_at": "2026-12-11T16:17:02.636484+00:00", "status": "On hold",
        "assignee": "Demo HVAC Technician", "category": "Roofing", "priority": "High",
        "created_at": "2026-12-10T16:17:02.636484+00:00", "hours_left": -96.2, "may_assign": false, "may_update": true,
        "assigned_to": "d0000000-0000-0000-0000-000000000009", "completed_at": null, "requested_by": "Coach"},
       {"id": "WO-1040", "sla": "At risk", "kind": "Corrective", "mine": true, "note": "", "room": "Room 118",
        "asset": {"key": "RTU-3", "name": "RTU-3 rooftop unit, 15 ton"}, "title": "Room too warm",
        "campus": {"key": "RBE", "lat": 29.6012, "lng": -95.6205, "name": "Riverbend Elementary (demo)"},
        "detail": "Room 118 at 83 F, RTU-3 short cycling", "due_at": "2026-12-16T16:17:02Z", "status": "In progress",
        "category": "HVAC", "priority": "Medium", "hours_left": 3.5, "may_update": true, "completed_at": null},
       {"id": "WO-1052", "sla": "Met", "kind": "Corrective", "mine": true, "room": "", "title": "Replace filter",
        "campus": {"key": "X", "lat": null, "lng": null, "name": "Central office (demo)"},
        "status": "Completed", "priority": "Low", "completed_at": "2026-12-14T10:00:00+00:00", "may_update": false}
     ],
     "waiting": [], "team": []}
    """##

    func testTheListIsReadAsTheServerSentIt() throws {
        let list = WorkOrderList(json: json(Self.list))
        XCTAssertTrue(list.allowed)
        XCTAssertFalse(list.mayAssign)
        XCTAssertEqual(list.mine.map(\.id), ["WO-1047", "WO-1040", "WO-1052"])
        XCTAssertEqual(list.open.map(\.id), ["WO-1047", "WO-1040"])
        XCTAssertEqual(list.finished.map(\.id), ["WO-1052"])
        XCTAssertEqual(list.next?.id, "WO-1047")

        let roof = try XCTUnwrap(list.next)
        XCTAssertEqual(roof.place, "Cypress Creek Elementary (demo), Gym")
        XCTAssertEqual(roof.assetName, "Gym roof, modified bitumen")
        XCTAssertTrue(roof.isOnHold)
        XCTAssertFalse(roof.isStarted)
        XCTAssertTrue(roof.mayUpdate)
        XCTAssertEqual(roof.deadline, "Past its response deadline")
        XCTAssertEqual(roof.tone, "bad")
        XCTAssertEqual(roof.hoursLeft, -96.2)
        XCTAssertEqual(roof.campus?.key, "CCE")
        XCTAssertEqual(try XCTUnwrap(roof.campus?.latitude), 29.5701, accuracy: 0.0001)
        XCTAssertTrue(try XCTUnwrap(roof.campus).canGiveDirections)
    }

    func testPostgresTimesWithLongFractionsAreRead() throws {
        let list = WorkOrderList(json: json(Self.list))
        let due = try XCTUnwrap(list.mine[0].dueAt)
        let parts = Fixtures.utc.dateComponents([.year, .month, .day, .hour, .minute, .second], from: due)
        XCTAssertEqual([parts.year, parts.month, parts.day, parts.hour, parts.minute, parts.second], [2026, 12, 11, 16, 17, 2])
        XCTAssertNotNil(list.mine[1].dueAt, "a time with no fraction is read too")
        XCTAssertNotNil(list.mine[2].completedAt)
        XCTAssertNil(list.mine[1].completedAt)
    }

    func testACampusWithNoPlaceOnTheMapGivesNoDirections() throws {
        let list = WorkOrderList(json: json(Self.list))
        let office = try XCTUnwrap(list.mine[2].campus)
        XCTAssertFalse(office.canGiveDirections)
        XCTAssertEqual(list.mine[2].place, "Central office (demo)")
        XCTAssertEqual(list.mine[2].tone, "ok", "a finished work order is never shown as late")
    }

    func testTheNextWorkOrderIsReadAloud() {
        let list = WorkOrderList(json: json(Self.list))
        XCTAssertEqual(list.spoken,
                       "You have 2 open work orders. Next is WO-1047, Roof leak in gym, at Cypress Creek Elementary (demo), Gym. Past its response deadline.")
        XCTAssertEqual(WorkOrderList(allowed: true).spoken, "You have no open work orders.")
        XCTAssertEqual(WorkOrderList(json: json(#"{"allowed": false, "reason": "Work orders are for the maintenance team."}"#)).spoken,
                       "Work orders are for the maintenance team.")
    }

    func testAManagerHearsHowManyNeedSomeone() {
        let list = WorkOrderList(json: json(##"""
        {"allowed": true, "may_assign": true, "mine": [],
         "waiting": [{"id": "WO-1060", "title": "Broken window", "status": "Open"}, {"id": "WO-1061", "title": "Leaky sink", "status": "Open"}],
         "team": [{"id": "d9", "name": "Demo HVAC Technician", "title": "HVAC Technician", "open": 4}]}
        """##))
        XCTAssertTrue(list.mayAssign)
        XCTAssertEqual(list.waiting.count, 2)
        XCTAssertEqual(list.team.first?.name, "Demo HVAC Technician")
        XCTAssertEqual(list.spoken, "You have no open work orders. 2 new work orders need someone.")
    }

    func testARowWithNoIDIsLeftOut() {
        let list = WorkOrderList(json: json(#"{"allowed": true, "mine": [{"title": "no id"}, {"id": "WO-1", "title": "ok"}]}"#))
        XCTAssertEqual(list.mine.map(\.id), ["WO-1"])
    }

    func testTheCardCarriesPartsAndStock() throws {
        let card = WorkOrderCard(json: json(##"""
        {"allowed": true, "id": "WO-1040", "title": "Room too warm", "status": "In progress", "may_update": true,
         "parts": [{"item": "CONT-30A", "name": "Contactor, 30 A", "qty": 1, "unit_cost": 22, "at": "2026-12-08T16:12:19.767766+00:00"}],
         "stock": [{"item": "FILT-20", "name": "Filter 20x20x2", "on_hand": 40}, {"name": "no key"}],
         "may_issue_parts": true, "team": []}
        """##))
        XCTAssertTrue(card.allowed)
        XCTAssertEqual(card.order?.id, "WO-1040")
        XCTAssertEqual(card.parts.map(\.name), ["Contactor, 30 A"])
        XCTAssertEqual(card.parts.first?.quantity, 1)
        XCTAssertNotNil(card.parts.first?.at)
        XCTAssertEqual(card.stock, [StockItem(key: "FILT-20", name: "Filter 20x20x2", onHand: 40)])
        XCTAssertTrue(card.mayIssueParts)
    }

    func testARefusedCardHasNoWorkOrder() {
        let card = WorkOrderCard(json: json(#"{"allowed": false, "reason": "That work order is not yours."}"#))
        XCTAssertFalse(card.allowed)
        XCTAssertNil(card.order)
        XCTAssertEqual(card.reason, "That work order is not yours.")
    }

    func testEachStepSendsOnlyWhatTheStacksOwnFunctionTakes() {
        XCTAssertEqual(WorkOrderArgs.card("WO-1"), json(#"{"p_id": "WO-1"}"#))
        XCTAssertEqual(WorkOrderArgs.start("WO-1"), json(#"{"p_id": "WO-1", "p_status": "In progress"}"#))
        XCTAssertEqual(WorkOrderArgs.hold("WO-1", note: "Waiting on a part"),
                       json(#"{"p_id": "WO-1", "p_status": "On hold", "p_note": "Waiting on a part"}"#))
        XCTAssertEqual(WorkOrderArgs.note("WO-1", "Checked the breaker"), json(#"{"p_id": "WO-1", "p_note": "Checked the breaker"}"#))
        XCTAssertEqual(WorkOrderArgs.complete("WO-1", note: "Replaced the contactor"),
                       json(#"{"p_id": "WO-1", "p_status": "Completed", "p_note": "Replaced the contactor"}"#))
        XCTAssertEqual(WorkOrderArgs.assign("WO-1", to: "d9"), json(#"{"p_id": "WO-1", "p_assign_to": "d9"}"#))
        XCTAssertEqual(WorkOrderArgs.issuePart("WO-1", item: "FILT-20", quantity: 2),
                       json(#"{"p_work_order": "WO-1", "p_item_key": "FILT-20", "p_qty": 2}"#))
    }

    func testTheWalkThroughFollowsTheWork() {
        let open = WorkOrder(id: "WO-1", title: "Leak", status: "Open")
        var progress = CloseOutStep.progress(for: open, partsUsed: 0, note: "")
        XCTAssertEqual(progress.done, [])
        XCTAssertEqual(progress.next, .getThere)

        let started = WorkOrder(id: "WO-1", title: "Leak", status: "In progress")
        progress = CloseOutStep.progress(for: started, partsUsed: 0, note: "  ")
        XCTAssertEqual(progress.done, [.getThere, .start])
        XCTAssertEqual(progress.next, .note, "finding the cause and parts are never required")

        progress = CloseOutStep.progress(for: started, partsUsed: 1, note: "Replaced the valve")
        XCTAssertEqual(progress.done, [.getThere, .start, .troubleshoot, .parts, .note])
        XCTAssertEqual(progress.next, .complete)

        let done = WorkOrder(id: "WO-1", title: "Leak", status: "Completed")
        progress = CloseOutStep.progress(for: done, partsUsed: 0, note: "")
        XCTAssertEqual(progress.done, Set(CloseOutStep.allCases))
        XCTAssertNil(progress.next)
    }

    func testClosingNeedsANoteTheNextPersonCanRead() {
        XCTAssertEqual(CloseOutStep.completeProblem(note: " "), "Say what you did before you close it.")
        XCTAssertNotNil(CloseOutStep.completeProblem(note: "Fixed it"))
        XCTAssertNil(CloseOutStep.completeProblem(note: "Replaced the contactor on RTU-3"))
    }

    func testClosingIsWalkedThroughTheSameDecisionCard() throws {
        let started = WorkOrder(id: "WO-1", title: "Leak", status: "In progress")
        let card = CloseOutReview.card(for: started, partsUsed: 2, note: "Replaced the valve under the sink")
        XCTAssertEqual(card.reasons.map(\.name), ["Started", "Your note", "Parts", "Deadline"])
        XCTAssertEqual(card.tone, "ok")
        XCTAssertEqual(card.summary, "All 4 checks passed.")
        let ready = CloseOutReview.decision(for: started, partsUsed: 2, note: "Replaced the valve under the sink")
        XCTAssertEqual(ready.options.map(\.choice), [.approve, .hold, .decline])
        XCTAssertEqual(ready.recommended, .approve)
        let notYet = try XCTUnwrap(ready.option(.decline))
        XCTAssertNil(notYet.call, "Not yet changes nothing")
    }

    func testAWorkOrderCantCloseWithoutANote() {
        let open = WorkOrder(id: "WO-1", title: "Leak", status: "Open")
        let card = CloseOutReview.card(for: open, partsUsed: 0, note: "")
        XCTAssertEqual(card.tone, "bad")
        XCTAssertEqual(card.reasons.first { $0.name == "Your note" }?.ok, false)
        let decision = CloseOutReview.decision(for: open, partsUsed: 0, note: "")
        XCTAssertNil(decision.option(.approve), "Close it is not offered until the note says what was done")
        XCTAssertEqual(decision.recommended, .decline)
        XCTAssertNotNil(decision.note)
    }

    /// Shaped like work_order_card() for a job that opened with steps (0820).
    static let stepped = ##"""
    {"allowed": true, "id": "WO-1", "title": "PM: RTU-3", "status": "In progress", "may_update": true,
     "checklist": {"title": "Change the filters", "safety": ["Lock out the disconnect"], "left": 2, "may_answer": true,
       "steps": [{"n": 1, "text": "Turn it off", "state": "Done", "by": "Demo HVAC Technician"}, {"n": 2, "text": "Swap the filters", "state": null}, {"n": 3, "text": "Turn it on", "state": null}]},
     "procedures": [{"id": "p1", "title": "Roof access"}]}
    """##

    func testAJobCarriesItsSteps() throws {
        let card = WorkOrderCard(json: json(Self.stepped))
        let list = try XCTUnwrap(card.checklist)
        XCTAssertEqual(list.leftWords, "2 of 3 steps left")
        XCTAssertEqual(list.steps.map(\.isDone), [true, false, false])
        XCTAssertEqual(list.safety, ["Lock out the disconnect"])
        XCTAssertEqual(card.procedures.map(\.title), ["Roof access"])
        XCTAssertNil(WorkOrderCard(json: json(#"{"allowed": true, "id": "WO-2", "checklist": null}"#)).checklist)
    }

    /// Others can be on a job beside the person who leads it (0828).
    func testAJobSaysWhoElseIsOnIt() throws {
        let helping = try XCTUnwrap(WorkOrder(json: json(#"{"id": "WO-1", "title": "x", "status": "In progress", "assignee": "Pat Lee", "mine": true, "lead": false, "crew": ["Sam Roy", "Tom Vu"], "may_update": true}"#)))
        XCTAssertTrue(helping.mine && helping.mayUpdate)
        XCTAssertFalse(helping.leads)
        XCTAssertEqual(helping.crewWords, "Sam Roy, Tom Vu")
        let alone = try XCTUnwrap(WorkOrder(json: json(#"{"id": "WO-2", "title": "x", "mine": true}"#)))
        XCTAssertTrue(alone.leads)
        XCTAssertNil(alone.crewWords)
    }

    func testAStepMarkedWithNoSignalWaitsAndShows() throws {
        let args = WorkOrderArgs.step("WO-1", 2, state: "Does not apply", at: Date(timeIntervalSince1970: 0))
        XCTAssertEqual(args["p_at"]?.string, "1970-01-01T00:00:00Z")
        XCTAssertTrue(Outbox.mayWait(.set_work_order_step, args))
        XCTAssertFalse(Outbox.mayWait(.put_work_order_steps, WorkOrderArgs.putSteps("WO-1", procedure: "p1")))
        var copy = OfflineCopy(name: "Demo", roleLabel: "Technician", district: "Demo", email: nil)
        copy.keep(card: json(Self.stepped), for: "WO-1")
        let waiting = [PendingChange(call: .set_work_order_step, args: args), PendingChange(call: .set_work_order_step, args: WorkOrderArgs.step("WO-1", 1, state: "Not done"))]
        let list = try XCTUnwrap(copy.card(for: "WO-1", pending: waiting)?.checklist)
        XCTAssertEqual(list.steps.map(\.state), [nil, "Does not apply", nil])
    }
}
