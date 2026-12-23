import XCTest
@testable import K12StackCore

final class OfflineTests: XCTestCase {
    func testOnlyWorkOrderChangesMayWait() {
        XCTAssertTrue(Outbox.mayWait(.update_work_order, WorkOrderArgs.start("WO-7")))
        XCTAssertTrue(Outbox.mayWait(.update_work_order, WorkOrderArgs.complete("WO-7", note: "Replaced the belt.")))
        XCTAssertTrue(Outbox.mayWait(.create_work_order,
                                     NewWorkOrder.args(title: "Leak", detail: nil, campusKey: nil, assetKey: nil, clientRef: "abc")))
        XCTAssertFalse(Outbox.mayWait(.create_work_order,
                                      NewWorkOrder.args(title: "Leak", detail: nil, campusKey: nil, assetKey: nil, clientRef: "")))
        XCTAssertFalse(Outbox.mayWait(.update_work_order, .object([:])))
        // Money and approvals need the checks read fresh.
        XCTAssertFalse(Outbox.mayWait(.approve_invoice, .object(["p_id": .string("41")])))
        XCTAssertFalse(Outbox.mayWait(.approve_absence, .object(["p_id": .string("9")])))
        XCTAssertFalse(Outbox.mayWait(.issue_part, WorkOrderArgs.issuePart("WO-7", item: "BELT", quantity: 1)))
    }

    func testADailyReportAndASiteItemMayWaitWithTheirOwnReference() {
        XCTAssertTrue(Outbox.mayWait(.save_field_report, .object(["p_client": .string("r1"), "p_day": .string("2026-12-01")])))
        XCTAssertTrue(Outbox.mayWait(.save_field_item, .object(["p_client": .string("i1")])))
        XCTAssertFalse(Outbox.mayWait(.save_field_item, .object(["p_client": .null])), "Without its reference it could be made twice")
        XCTAssertFalse(Outbox.mayWait(.sign_field_report, .object(["p_id": .string("DR-1")])), "Signing needs a signal")
        XCTAssertFalse(Outbox.mayWait(.close_field_item, .object(["p_id": .string("FI-1")])))
        let report = PendingChange(call: .save_field_report, args: .object(["p_client": .string("r1")]))
        XCTAssertEqual(Outbox.sent(report, reply: json(#"{"allowed": false, "reason": "The report is signed."}"#)),
                       .refused("Your daily report was not saved: The report is signed."))
        let written = PendingChange(call: .save_field_report, args: .object(["p_fields": .object(["work": .string("Poured the slab.")])]))
        XCTAssertEqual(Outbox.withWords(written, "It was not saved."), "It was not saved.\nWhat you wrote: Poured the slab.")
        XCTAssertEqual(Outbox.withWords(report, "It was not saved."), "It was not saved.")
    }

    func testAJobSiteScreenIsKeptOnlyWhenTheServerSaysSo() {
        var copy = OfflineCopy(name: "A", roleLabel: "", district: "", email: nil, person: "p1")
        let key = OfflineCopy.screenKey("projects", "Site items", nil)
        copy.keep(screen: json(#"{"allowed": true}"#), for: key)
        XCTAssertNil(copy.screens?[key])
        copy.keep(screen: json(#"{"allowed": true, "offline": true}"#), for: key)
        XCTAssertNotNil(copy.screens?[key])
        let day = Date(timeIntervalSince1970: 1_800_000_000)
        for n in 1...20 { copy.keep(screen: json(#"{"allowed": true, "offline": true}"#), for: "x\(n)", at: day.addingTimeInterval(Double(n) * 60)) }
        XCTAssertEqual(copy.screens?.count, OfflineCopy.mostScreens)
        XCTAssertNotNil(copy.screens?["x20"])
        XCTAssertEqual(copy.screenTimes?["x20"], day.addingTimeInterval(1200), "each one keeps its own time")
        XCTAssertNil(copy.screens?["x2"], "the one read longest ago goes first")
        XCTAssertNotNil(copy.screens?["x15"])
    }

    func testOnlyAMissingSignalCountsAsOffline() {
        XCTAssertTrue(Outbox.isOffline(ServerError.transport("The Internet connection appears to be offline.")))
        XCTAssertFalse(Outbox.isOffline(ServerError.rejected(status: 400, code: nil, message: "No")))
        XCTAssertFalse(Outbox.isOffline(ServerError.signedOut))
    }

    func testTheListKeepsItsOrderAndHasALimit() {
        var list: [PendingChange] = []
        for n in 1...Outbox.most {
            list = Outbox.adding(PendingChange(call: .update_work_order, args: WorkOrderArgs.note("WO-\(n)", "n")), to: list)!
        }
        XCTAssertNil(Outbox.adding(PendingChange(call: .update_work_order, args: WorkOrderArgs.start("WO-0")), to: list))
        XCTAssertEqual(list.first?.workOrder, "WO-1")
        XCTAssertEqual(list.last?.workOrder, "WO-\(Outbox.most)")
    }

    func testItSurvivesBeingSavedAndDropsWhatMayNotWait() throws {
        let kept = PendingChange(call: .update_work_order, args: WorkOrderArgs.complete("WO-7", note: "Done"))
        var bad = PendingChange(call: .update_work_order, args: .object([:]))
        bad.call = "approve_invoice"
        let back = Outbox.decoded(Outbox.encoded([kept, bad]))
        XCTAssertEqual(back, [kept])
        XCTAssertEqual(Outbox.decoded(Data("not json".utf8)), [])
    }

    func testWhatTheServerSaidWhenItWasSentAgain() {
        let close = PendingChange(call: .update_work_order, args: WorkOrderArgs.complete("WO-7", note: "Done"))
        XCTAssertEqual(Outbox.sent(close, reply: json(#"{"allowed": true}"#)), .done)
        XCTAssertEqual(Outbox.sent(close, reply: json(#"{"allowed": false, "reason": "WO-7 is completed."}"#)), .done)
        let start = PendingChange(call: .update_work_order, args: WorkOrderArgs.start("WO-7"))
        XCTAssertEqual(Outbox.sent(start, reply: json(#"{"allowed": false, "reason": "WO-7 is completed."}"#)),
                       .refused("Your change to WO-7 was not saved: WO-7 is completed."))
    }

    func testWaitingWords() {
        XCTAssertNil(Outbox.waitingWords(0))
        XCTAssertEqual(Outbox.waitingWords(1), "1 change will send when you're back online.")
        XCTAssertEqual(Outbox.waitingWords(3), "3 changes will send when you're back online.")
    }

    func testAnOldCopyIsNotShown() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let copy = OfflineCopy(savedAt: now.addingTimeInterval(-3600), name: "Pat Rivera", roleLabel: "Technician",
                               district: "Demo ISD", email: nil, work: .array([]), workOrders: nil)
        XCTAssertTrue(copy.isUsable(now: now))
        XCTAssertFalse(copy.isUsable(now: now.addingTimeInterval(OfflineCopy.keptFor)))
        XCTAssertEqual(OfflineCopy.decoded(copy.encoded), copy)
        XCTAssertTrue(copy.offlineWords(now: now).hasPrefix("You're offline. This is what K12 Stack sent at "))
    }

    func testTheAreasListIsKeptSoItShowsAtOnce() {
        let areas = json(#"[{"area": "Maintenance", "screens": [{"stack": "work_orders", "screen": "Overview", "title": "Overview", "symbol": "wrench"}]}]"#)
        let copy = OfflineCopy(name: "Pat Rivera", roleLabel: "Technician", district: "Demo ISD", email: nil, areas: areas)
        let back = OfflineCopy.decoded(copy.encoded)
        XCTAssertEqual(back, copy)
        let kept = back?.areas.map { AppArea.list($0) } ?? []
        XCTAssertEqual(kept.first?.screens.first?.title, "Overview")
        // A copy kept by an older app, before it kept the Areas list, still opens.
        var older = copy
        older.areas = nil
        XCTAssertNotNil(OfflineCopy.decoded(older.encoded))
        XCTAssertNil(OfflineCopy.decoded(older.encoded)?.areas)
    }

    func testACopyIsShownOnlyToThePersonItWasKeptFor() {
        let mine = OfflineCopy(name: "Pat Rivera", roleLabel: "Payroll Manager", district: "Demo ISD", email: nil,
                               work: .array([]), person: "d0000000-0000-0000-0000-000000000031")
        XCTAssertTrue(mine.belongs(to: "d0000000-0000-0000-0000-000000000031"))
        XCTAssertFalse(mine.belongs(to: "d0000000-0000-0000-0000-000000000007"))
        XCTAssertFalse(mine.belongs(to: nil))
        XCTAssertEqual(OfflineCopy.decoded(mine.encoded)?.person, "d0000000-0000-0000-0000-000000000031")
        // A copy kept by an earlier build has no person, so it is nobody's.
        let older = OfflineCopy(name: "Pat Rivera", roleLabel: "Payroll Manager", district: "Demo ISD", email: nil)
        XCTAssertFalse(older.belongs(to: "d0000000-0000-0000-0000-000000000031"))
    }

    func testWorkOrdersOpenOfflineWithTheWaitingChangesOnThem() {
        let list = json(#"{"allowed": true, "mine": [{"id": "WO-7", "title": "No heat", "status": "Dispatched"}], "waiting": []}"#)
        var copy = OfflineCopy(name: "Pat Rivera", roleLabel: "Technician", district: "Demo ISD", email: nil,
                               work: nil, workOrders: list)
        let start = PendingChange(call: .update_work_order, args: WorkOrderArgs.start("WO-7"))
        XCTAssertEqual(copy.workOrderList(pending: [start])?.mine.first?.status, "In progress")
        XCTAssertEqual(copy.card(for: "WO-7", pending: [])?.order?.status, "Dispatched")
        XCTAssertEqual(copy.card(for: "WO-7", pending: [start])?.order?.status, "In progress")
        XCTAssertNil(copy.card(for: "WO-8", pending: []))

        copy.keep(card: json(#"{"allowed": true, "id": "WO-7", "title": "No heat", "status": "Dispatched", "parts": [{"item": "BELT", "qty": 1}]}"#), for: "WO-7")
        XCTAssertEqual(copy.card(for: "WO-7", pending: [])?.parts.count, 1)
        copy.keep(card: json(#"{"allowed": false, "reason": "No"}"#), for: "WO-9")
        XCTAssertNil(copy.cards?["WO-9"])
        for n in 0..<(OfflineCopy.mostCards + 5) {
            copy.keep(card: json(#"{"allowed": true, "id": "WO-\#(n + 100)", "title": "t"}"#), for: "WO-\(n + 100)")
        }
        XCTAssertEqual(copy.cards?.count, OfflineCopy.mostCards)
        XCTAssertNotNil(copy.cards?["WO-7"], "a card still on the list is kept")
    }
}
