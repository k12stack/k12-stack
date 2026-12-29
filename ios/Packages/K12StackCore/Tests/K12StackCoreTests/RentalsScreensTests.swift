import XCTest
@testable import K12StackCore

/// The Facility Rental Stack's screens on the phone (0283): reading each screen's answer, the request's decision card,
/// the forms' arguments, and the words each screen says.
final class RentalsScreensTests: XCTestCase {
    private func json(_ text: String) -> JSONValue { (try? JSONValue.parse(Data(text.utf8))) ?? .null }

    private var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/Chicago") ?? .current
        return c
    }

    private let waiting = #"""
    {"id": "RES-5009", "event": "Coaches certification class", "org": "o1", "org_name": "Demo Soccer Club (synthetic)",
     "org_status": "Verified", "rate_class": "Nonprofit", "insurance_expires": "2027-12-21", "venue": "v1",
     "venue_name": "Library", "campus": "Oak Park Middle (demo)", "capacity": 60, "attendance": 25, "layout": "As is",
     "series": false, "slot": {"day": "2027-01-02", "day_words": "Saturday, January 2", "time": "12:00 PM",
     "when": "Sat, Jan 2, 12:00 PM to 3:00 PM", "hours": 3.0, "starts": "2027-01-02T18:00:00+00:00",
     "ends": "2027-01-02T21:00:00+00:00"}, "total": 350.00, "deposit": 100.00, "rent": 90, "custodial": 160,
     "waived": 0, "max_waive": 250.00, "balance": 350.00, "paid": 0, "status": "Requested", "past": false,
     "checks": {"verified": true, "insured": true, "problem": null}}
    """#

    private let blocked = #"""
    {"id": "RES-5010", "event": "Robotics scrimmage", "org": "o5", "org_name": "Sugar Creek Robotics (synthetic)",
     "org_status": "Pending", "rate_class": "Nonprofit", "insurance_expires": null, "venue": "v2", "venue_name": "Main gym",
     "campus": "Riverbend Elementary (demo)", "capacity": 300, "attendance": 40, "layout": "Classroom", "series": true,
     "slot": {"when": "Fri, Jan 8, 6:00 PM to 8:00 PM"}, "total": 380, "deposit": 100, "max_waive": 280,
     "balance": 380, "status": "Requested", "checks": {"verified": false, "insured": false, "problem": "District use: STAAR testing."}}
    """#

    // MARK: Requests

    func testARequestReadsAndSaysWhoHasItNext() throws {
        let r = try XCTUnwrap(RentalsScreens.Request(json: json(waiting)))
        XCTAssertEqual(r.orgName, "Demo Soccer Club", "the demo marker is dropped")
        XCTAssertEqual(r.placeWords, "Library, Oak Park Middle")
        XCTAssertEqual(r.sizeWords, "25 people · As is")
        XCTAssertEqual(r.totalWords, "$350.00")
        XCTAssertEqual(r.slot.when, "Sat, Jan 2, 12:00 PM to 3:00 PM")
        XCTAssertEqual(r.slot.day, "2027-01-02")
        XCTAssertNotNil(r.slot.starts)
        XCTAssertEqual(r.checks?.pass, true)
        XCTAssertEqual(r.nextWords, "Waiting on Facility Rentals to approve or deny it. The renter is told either way.")
        XCTAssertFalse(r.mayWaive, "a waiting request has nothing to waive yet")
        XCTAssertNil(RentalsScreens.Request(json: json(#"{"event": "No id"}"#)))
    }

    func testARequestSaysWhatTheRenterWasEmailed() throws {
        let quiet = try XCTUnwrap(RentalsScreens.Request(json: json(waiting)))
        XCTAssertNil(quiet.toldWords, "nothing has been sent about it")
        let told = try XCTUnwrap(RentalsScreens.Request(json: json(#"{"id": "RES-5011", "status": "Approved", "told": {"what": "approved", "ok": true, "words": "Emailed pat@example.org on Jan 2 (approved)"}}"#)))
        XCTAssertEqual(told.toldWords, "Emailed pat@example.org on Jan 2 (approved)")
    }

    func testTheCardRunsApprovalsChecksAndRecommendsApprove() throws {
        let r = try XCTUnwrap(RentalsScreens.Request(json: json(waiting)))
        let card = r.card()
        XCTAssertEqual(card.title, "Coaches certification class")
        XCTAssertEqual(card.reasons.map(\.name), ["Organization verified", "Insurance covers the event", "The date is clear"])
        XCTAssertTrue(card.reasons.allSatisfy { $0.ok == true })
        XCTAssertEqual(card.tone, "ok")
        XCTAssertTrue(card.reasons[1].text.contains("Dec 21, 2027"))
        let decision = try XCTUnwrap(r.decision(canDecide: true))
        XCTAssertEqual(decision.recommended, .approve)
        XCTAssertEqual(decision.option(.approve)?.call, .approve_reservation)
        XCTAssertNil(decision.option(.hold)?.call, "holding changes nothing on the server")
        XCTAssertEqual(decision.option(.decline)?.call, .deny_reservation)
        XCTAssertEqual(decision.option(.decline)?.needsReason, true, "the renter reads the reason")
        XCTAssertNil(r.decision(canDecide: false), "someone off the approver list sees the card without choices")
    }

    func testAFailedCheckStopsTheRecommendation() throws {
        let r = try XCTUnwrap(RentalsScreens.Request(json: json(blocked)))
        let card = r.card()
        XCTAssertEqual(card.tone, "bad")
        XCTAssertEqual(card.reasons.map(\.ok), [false, false, false])
        XCTAssertEqual(card.reasons[2].text, "District use: STAAR testing.")
        XCTAssertNotNil(card.reasons[0].fix)
        XCTAssertTrue(card.lines.contains { $0.label == "Series" })
        XCTAssertEqual(r.decision(canDecide: true)?.recommended, .hold)
        XCTAssertTrue(r.nextWords.contains("A check below stops approval"))
    }

    func testTheRequestsListReadsCountsAndBookingChoices() {
        let list = RentalsScreens.Requests(json: json(#"""
        {"allowed": true, "status": "Requested", "staff": true, "can_decide": true, "can_waive": false, "can_book": true,
         "counts": {"Requested": 5, "Approved": 9, "Denied": 1},
         "requests": [\#(waiting)],
         "orgs": [{"id": "o1", "name": "Demo Soccer Club (synthetic)", "status": "Verified", "rate_class": "Nonprofit"}],
         "venues": [{"id": "v1", "name": "Library", "campus": "Oak Park Middle (demo)", "kind": "Library", "capacity": 60}],
         "layouts": ["Banquet", "As is"]}
        """#))
        XCTAssertTrue(list.allowed)
        XCTAssertEqual(list.requests.count, 1)
        XCTAssertEqual(list.label("Requested"), "Requested (5)")
        XCTAssertEqual(list.label("Cancelled"), "Cancelled (0)")
        XCTAssertEqual(list.label("All"), "All (15)")
        XCTAssertEqual(list.orgs.first?.label, "Demo Soccer Club (Verified)")
        XCTAssertEqual(list.venues.first?.label, "Library, Oak Park Middle · up to 60")
        XCTAssertEqual(list.layouts, ["Banquet", "As is"])
        XCTAssertEqual(list.emptyWords, "Nothing waits for a decision.")
        let refused = RentalsScreens.Requests(json: json(#"{"allowed": false, "reason": "Booking requests are for Facility Rentals staff. Ask them."}"#))
        XCTAssertFalse(refused.allowed)
        XCTAssertEqual(refused.reason, "Booking requests are for Facility Rentals staff. Ask them.")
        XCTAssertEqual(RentalsScreens.requestsArgs("Nope"), .object(["p_status": .string("Requested")]))
    }

    func testDenyAndWaiveNeedTheirWords() throws {
        XCTAssertNil(RentalsScreens.denyArgs("RES-1", reason: "  "))
        XCTAssertEqual(RentalsScreens.denyArgs("RES-1", reason: " Floor work "),
                       .object(["p_id": .string("RES-1"), "p_reason": .string("Floor work")]))
        var r = try XCTUnwrap(RentalsScreens.Request(json: json(waiting)))
        r.status = "Approved"
        XCTAssertTrue(r.mayWaive)
        XCTAssertNil(RentalsScreens.waiveArgs(r, amount: "300", purpose: "Concert"), "more than the fees")
        XCTAssertNil(RentalsScreens.waiveArgs(r, amount: "100", purpose: ""), "no public purpose")
        XCTAssertEqual(RentalsScreens.waiveArgs(r, amount: "$250", purpose: "Free concert"),
                       .object(["p_id": .string("RES-5009"), "p_amount": .number(250), "p_public_purpose": .string("Free concert")]))
        XCTAssertEqual(RentalsScreens.waiveProblem(r, amount: "300", purpose: "x"),
                       "A waiver can cover up to $250.00. The deposit can't be waived.")
        XCTAssertNil(RentalsScreens.waiveProblem(r, amount: "250", purpose: "Free concert"))
    }

    // MARK: Overview

    func testTheOverviewSaysWhatNeedsAPersonFirst() {
        let o = RentalsScreens.Overview(json: json(#"""
        {"allowed": true, "waiting": 5, "upcoming": 9, "billed": 5570, "balance_due": 3385, "owing": 7, "waived": 610,
         "orgs_pending": 1, "can_decide": true, "next": [\#(waiting)],
         "revenue": [{"venue": "Main gym", "campus": "Riverbend Elementary (demo)", "month": "2026-12-01", "month_words": "Dec 2026",
                      "bookings": 3, "hours": 6.0, "billed": 960}]}
        """#))
        XCTAssertEqual(o.headline, "5 requests wait for a decision by you.")
        XCTAssertEqual(o.next.count, 1)
        XCTAssertEqual(o.revenue.first?.campus, "Riverbend Elementary")
        var quiet = o
        quiet.waiting = 0
        quiet.orgsPending = 0
        XCTAssertEqual(quiet.headline, "Nothing waits for a decision. 7 bookings still owe money.")
    }

    // MARK: Booking

    func testABookingNeedsEverythingAndStaffNameTheGroup() {
        let now = GameTickets.date("2026-12-21T16:00:00+00:00") ?? Date()
        var draft = RentalsScreens.BookingDraft(staff: false, noticeDays: 7, now: now, calendar: calendar)
        XCTAssertEqual(RentalsScreens.dayText(draft.starts, calendar), "2026-12-29", "past the seven days' notice")
        XCTAssertEqual(calendar.component(.hour, from: draft.starts), 18)
        XCTAssertNil(draft.args(staff: false))
        XCTAssertEqual(draft.problem(staff: false), "Choose a venue.")
        draft.venue = "v1"
        draft.event = "U12 practice"
        draft.repeating = "weekly"
        draft.times = 4
        let args = draft.args(staff: false)
        XCTAssertEqual(args?["p_count"], .number(4))
        XCTAssertEqual(args?["p_repeat"], .string("weekly"))
        XCTAssertNil(args?["p_org"], "a renter books for their own group; the server knows which")
        XCTAssertNil(draft.args(staff: true), "staff must choose the organization")
        draft.org = "o1"
        XCTAssertEqual(draft.args(staff: true)?["p_org"], .string("o1"))
        draft.repeating = "once"
        XCTAssertEqual(draft.args(staff: true)?["p_count"], .number(1))
        let staffDraft = RentalsScreens.BookingDraft(staff: true, now: now, calendar: calendar)
        XCTAssertEqual(RentalsScreens.dayText(staffDraft.starts, calendar), "2026-12-23")
    }

    func testAQuoteAndTheBookingAnswerReadInWords() {
        let start = GameTickets.date("2027-01-10T00:00:00+00:00") ?? Date()
        let args = RentalsScreens.quoteArgs(venue: "v1", org: "o1", starts: start, hours: 2)
        XCTAssertEqual(args?["p_during"]?.string?.hasPrefix("["), true)
        XCTAssertEqual(args?["p_during"]?.string?.hasSuffix(")"), true)
        XCTAssertNil(RentalsScreens.quoteArgs(venue: "", org: "o1", starts: start, hours: 2))
        let q = RentalsScreens.Quote(json: json(#"{"hours": 2, "rate_class": "Nonprofit", "hourly": 50, "rent": 100, "equipment": 0, "layout": 0, "custodial": 120, "deposit": 100, "total": 320}"#))
        XCTAssertEqual(q.basisWords, "2 hours at $50.00 an hour (Nonprofit)")
        XCTAssertEqual(q.rows.map(\.label), ["Rent", "Equipment", "Layout", "Custodial", "Deposit"])
        let answer = RentalsScreens.booked(json(#"""
        {"allowed": true, "dates": [{"starts": "2027-01-10T00:00:00+00:00", "created": true, "id": "RES-6000", "total": "320.00"},
                                    {"starts": "2027-01-17T00:00:00+00:00", "created": false, "reason": "District use: STAAR testing."}]}
        """#))
        XCTAssertTrue(answer.allowed)
        XCTAssertEqual(answer.dates.first?.total, 320)
        XCTAssertEqual(answer.dates.last?.reason, "District use: STAAR testing.")
        XCTAssertEqual(RentalsScreens.bookedWords(answer.dates),
                       "1 date requested. 1 date could not be booked; the reasons are below. Facility Rentals confirms insurance and rate class before approving.")
    }

    // MARK: Calendar

    func testTheCalendarGroupsByTheDistrictsDay() {
        let agenda = RentalsScreens.Agenda(json: json(#"""
        {"allowed": true, "items": [
          {"kind": "blackout", "id": "b1", "title": "Buildings closed", "where": "District-wide",
           "slot": {"day": "2026-12-24", "day_words": "Thursday, December 24", "time": "12:00 AM"}, "through_words": "Saturday, December 26"},
          {"kind": "booking", "id": "RES-1", "title": "Soccer", "org_name": "Demo Soccer Club (synthetic)", "venue_name": "Main gym",
           "campus": "Riverbend Elementary (demo)", "status": "Approved",
           "slot": {"day": "2026-12-24", "day_words": "Thursday, December 24", "time": "6:00 PM"}},
          {"kind": "booking", "id": "RES-2", "title": "Choir", "org_name": "Grace Choir", "venue_name": "Auditorium",
           "campus": "Founders High", "status": "Requested", "slot": {"day": "2026-12-30", "day_words": "Wednesday, December 30", "time": "7:00 PM"}}]}
        """#))
        XCTAssertEqual(agenda.days.map(\.day), ["2026-12-24", "2026-12-30"])
        XCTAssertEqual(agenda.days[0].words, "Thursday, December 24")
        XCTAssertEqual(agenda.days[0].items.map(\.timeWords), ["All day", "6:00 PM"])
        XCTAssertEqual(agenda.days[0].items[0].detailWords, "District-wide, through Saturday, December 26")
        XCTAssertEqual(agenda.days[0].items[1].detailWords, "Main gym, Riverbend Elementary · Demo Soccer Club")
    }

    // MARK: Payments

    func testAPaymentIsMoneyInAndNeverACardNumber() {
        XCTAssertTrue(RentalsScreens.looksLikeCard("4111111111111111"))
        XCTAssertFalse(RentalsScreens.looksLikeCard("Check 7781"))
        XCTAssertNil(RentalsScreens.paymentArgs("RES-1", amount: "50", method: "Card (processor)", reference: "4111 1111 1111 1111".replacingOccurrences(of: " ", with: "")))
        XCTAssertNil(RentalsScreens.paymentArgs("RES-1", amount: "0", method: "Check", reference: ""))
        XCTAssertNil(RentalsScreens.paymentArgs("RES-1", amount: "50", method: "Wire to me", reference: ""))
        XCTAssertEqual(RentalsScreens.paymentArgs("RES-1", amount: "1,250.50", method: "Check", reference: " 7781 "),
                       .object(["p_id": .string("RES-1"), "p_amount": .number(1250.5), "p_method": .string("Check"), "p_reference": .string("7781")]))
        XCTAssertNil(RentalsScreens.paymentArgs("RES-1", amount: "40", method: "Cash", reference: "")?["p_reference"])
        XCTAssertEqual(RentalsScreens.paymentProblem(amount: "40", reference: "4111111111111111"),
                       "That looks like a card number. Record the processor's receipt number instead.")
        let p = RentalsScreens.Payments(json: json(#"""
        {"allowed": true, "can_record": true, "methods": ["Check", "Cash"], "due": [\#(waiting)],
         "received": [{"id": 1, "reservation": "RES-5000", "event": "Soccer", "org_name": "Demo Soccer Club (synthetic)", "amount": 320,
                       "method": "Check", "reference": "Demo check", "received_words": "Dec 21, 2026"}]}
        """#))
        XCTAssertEqual(p.dueTotal, 350)
        XCTAssertEqual(p.received.first?.id, "1")
        XCTAssertEqual(p.methods, ["Check", "Cash"])
    }

    // MARK: Organizations

    func testInsuranceIsReadAsTheWebsiteWarns() {
        XCTAssertEqual(RentalsScreens.insurance(nil, today: "2026-12-21").tone, "bad")
        XCTAssertEqual(RentalsScreens.insurance("2026-12-01", today: "2026-12-21").words, "Insurance expired Dec 1, 2026")
        XCTAssertEqual(RentalsScreens.insurance("2027-01-15", today: "2026-12-21").tone, "warn", "within 60 days")
        XCTAssertEqual(RentalsScreens.insurance("2027-12-21", today: "2026-12-21").words, "Insured through Dec 21, 2027")
        let orgs = RentalsScreens.Orgs(json: json(#"""
        {"allowed": true, "can_verify": true, "today": "2026-12-21", "orgs": [
          {"id": "a", "name": "Choir", "status": "Verified", "rate_class": "Nonprofit", "insurance_expires": "2027-02-01"},
          {"id": "b", "name": "Robotics (synthetic)", "status": "Pending", "rate_class": "Nonprofit", "insurance_expires": null}]}
        """#))
        XCTAssertEqual(orgs.needsFirst.map(\.id), ["b", "a"])
        XCTAssertEqual(orgs.orgs[1].name, "Robotics")
        let expires = RentalsScreens.date(fromDay: "2027-06-30", calendar: calendar) ?? Date()
        XCTAssertEqual(RentalsScreens.verifyArgs(org: "b", rateClass: "Nonprofit", expires: expires, status: "Verified", calendar: calendar),
                       .object(["p_org": .string("b"), "p_rate_class": .string("Nonprofit"),
                                "p_insurance_expires": .string("2027-06-30"), "p_status": .string("Verified")]))
        XCTAssertNil(RentalsScreens.verifyArgs(org: "b", rateClass: "Friends", expires: expires, status: "Verified"))
        let now = GameTickets.date("2026-12-21T16:00:00+00:00") ?? Date()
        let old = RentalsScreens.date(fromDay: "2026-11-30", calendar: calendar) ?? Date()
        XCTAssertNotNil(RentalsScreens.verifyProblem(expires: old, status: "Verified", now: now, calendar: calendar))
        XCTAssertNil(RentalsScreens.verifyProblem(expires: old, status: "Suspended", now: now, calendar: calendar))
    }

    // MARK: Venues

    func testAVenueFormKeepsItsNameAndBuildsRates() {
        let venues = RentalsScreens.Venues(json: json(#"""
        {"allowed": true, "can_save": true, "campuses": [{"key": "RBE", "name": "Riverbend Elementary (demo)"}],
         "venues": [{"id": "v1", "name": "Main gym", "kind": "Gym", "capacity": 300,
                     "rates": {"Nonprofit": 50, "Commercial": 120, "District partner": 0}, "deposit": 100, "custodial_rate": 40,
                     "hvac_zone": "RBE-AHU-2", "active": true, "campus": "Riverbend Elementary (demo)", "campus_key": "RBE", "upcoming": 4}]}
        """#))
        XCTAssertEqual(venues.campuses.first?.name, "Riverbend Elementary")
        XCTAssertEqual(venues.byCampus.first?.campus, "Riverbend Elementary")
        let gym = venues.venues[0]
        XCTAssertEqual(gym.ratesWords, "Nonprofit $50.00, Commercial $120.00, District partner $0.00 an hour")
        let draft = RentalsScreens.VenueDraft(venue: gym)
        XCTAssertFalse(draft.isNew)
        XCTAssertEqual(draft.commercial, "120")
        let args = draft.args()
        XCTAssertEqual(args?["p_location_key"], .string("RBE"))
        XCTAssertEqual(args?["p_name"], .string("Main gym"))
        XCTAssertEqual(args?["p_rates"]?["District partner"], .number(0))
        XCTAssertEqual(args?["p_hvac_zone"], .string("RBE-AHU-2"))
        var fresh = RentalsScreens.VenueDraft()
        XCTAssertEqual(fresh.problem, "Choose the campus.")
        fresh.campusKey = "RBE"
        fresh.name = "Cafeteria"
        fresh.capacity = "250"
        XCTAssertNil(fresh.problem)
        XCTAssertNil(fresh.args()?["p_hvac_zone"], "no zone is sent as none")
        fresh.commercial = "lots"
        XCTAssertNotNil(fresh.problem)
    }

    // MARK: Blackouts

    func testABlackoutCoversWholeDays() {
        let now = GameTickets.date("2026-12-21T16:00:00+00:00") ?? Date()
        var draft = RentalsScreens.BlackoutDraft(now: now, calendar: calendar)
        XCTAssertNil(draft.args(calendar: calendar), "a reason is needed")
        draft.reason = "STAAR testing"
        draft.through = calendar.date(byAdding: .day, value: 1, to: draft.from) ?? draft.from
        draft.campusKey = "FHS"
        let args = draft.args(calendar: calendar)
        XCTAssertEqual(args?["p_starts"]?.string.flatMap { GameTickets.date($0) }, GameTickets.date("2026-12-21T06:00:00+00:00"))
        XCTAssertEqual(args?["p_ends"]?.string.flatMap { GameTickets.date($0) }, GameTickets.date("2026-12-23T06:00:00+00:00"))
        XCTAssertEqual(args?["p_location_key"], .string("FHS"))
        draft.campusKey = ""
        XCTAssertNil(draft.args(calendar: calendar)?["p_location_key"], "district-wide sends no campus")
        draft.through = calendar.date(byAdding: .day, value: -3, to: draft.from) ?? draft.from
        XCTAssertEqual(draft.problem(calendar: calendar), "The last day can't be before the first.")
        let list = RentalsScreens.Blackouts(json: json(#"""
        {"allowed": true, "can_save": true, "blackouts": [
          {"id": "1", "reason": "Staff day", "where": "Oak Park Middle (demo)", "from_words": "Tue, Dec 1, 2026", "through_words": "Tue, Dec 1, 2026", "past": true},
          {"id": "2", "reason": "Holiday", "where": "District-wide", "from_words": "Thu, Dec 24, 2026", "through_words": "Sat, Dec 26, 2026", "past": false, "blocked": 2, "first_day": "2026-12-24", "last_day": "2026-12-26", "campus": null, "one_venue": false}]}
        """#))
        XCTAssertEqual(list.upcoming.map(\.id), ["2"])
        XCTAssertEqual(list.earlier.map(\.id), ["1"])
        XCTAssertEqual(list.earlier[0].datesWords, "Tue, Dec 1, 2026")
        XCTAssertEqual(list.upcoming[0].datesWords, "Thu, Dec 24, 2026 through Sat, Dec 26, 2026")
        XCTAssertEqual(list.earlier[0].place, "Oak Park Middle")
        // It can be changed or taken away (0783)
        let change = RentalsScreens.blackoutForm(list.upcoming[0], campuses: [])
        var values = SafetyScreens.values(change.fields)
        XCTAssertEqual(values["last"], "2026-12-26")
        values["last"] = "2026-12-27"
        let sent = change.calls(values)?.first
        XCTAssertEqual(sent?.call, .change_blackout)
        XCTAssertEqual(sent?.args["p_first"]?.string, "2026-12-24")
        XCTAssertEqual(sent?.args["p_last"]?.string, "2026-12-27")
        XCTAssertEqual(RentalsScreens.removeBlackoutForm(list.upcoming[0]).calls([:])?.first?.call, .remove_blackout)
    }

    // MARK: The renter's menu

    func testTheRenterSeesTheirOwnGroupAndBookings() {
        let book = RentalsScreens.Book(json: json(#"""
        {"allowed": true, "org": {"id": "o5", "name": "Sugar Creek Robotics (synthetic)", "status": "Pending", "rate_class": "Nonprofit"},
         "notice_days": 7, "venues": [{"id": "v1", "name": "Main gym", "campus": "Riverbend Elementary (demo)", "kind": "Gym",
         "capacity": 300, "hourly": 50, "custodial_rate": 40, "deposit": 100}]}
        """#))
        XCTAssertEqual(book.orgName, "Sugar Creek Robotics")
        XCTAssertTrue(book.introWords.contains("7 days' notice"))
        XCTAssertTrue(book.introWords.contains("pending"))
        XCTAssertEqual(book.venues[0].priceWords,
                       "$50.00 an hour for your rate class, plus custodial $40.00 an hour and a $100.00 deposit.")
        XCTAssertEqual(book.layouts, RentalsScreens.layouts, "the district's layouts, or the website's list")
        XCTAssertEqual(book.choices.first?.label, "Main gym, Riverbend Elementary · up to 300")
        let mine = RentalsScreens.MyBookings(json: json(#"""
        {"allowed": true, "org_name": "Demo Soccer Club (synthetic)", "bookings": [
          {"id": "RES-1", "event": "Practice", "venue_name": "Main gym", "campus": "Riverbend Elementary (demo)",
           "slot": {"when": "Wed, Dec 30, 6:00 PM to 8:00 PM"}, "total": 320, "balance": 160, "paid": 160, "status": "Approved", "can_cancel": true},
          {"id": "RES-2", "event": "Clinic", "venue_name": "Main gym", "campus": "", "total": 300, "balance": 300,
           "status": "Denied", "status_reason": "Floor work", "can_cancel": false}]}
        """#))
        XCTAssertEqual(mine.owed, 160, "only approved bookings are owed")
        XCTAssertEqual(mine.bookings[0].nextWords, "Approved. $160.00 is still owed; pay the district as it asks.")
        XCTAssertEqual(mine.bookings[1].place, "Main gym")
        XCTAssertEqual(mine.bookings[1].statusReason, "Floor work")
        let refused = RentalsScreens.MyBookings(json: json(#"{"allowed": false, "reason": "My bookings is for a renter. Staff use Requests."}"#))
        XCTAssertFalse(refused.allowed)
    }

    // MARK: Words

    func testMoneyAndNumbersReadAsAPersonWritesThem() {
        XCTAssertEqual(RentalsScreens.money(0), "$0.00")
        XCTAssertEqual(RentalsScreens.money(5570), "$5,570.00")
        XCTAssertEqual(RentalsScreens.money(1234567.5), "$1,234,567.50")
        XCTAssertEqual(RentalsScreens.money(-12.3), "-$12.30")
        XCTAssertEqual(RentalsScreens.number("$1,250.50"), 1250.5)
        XCTAssertNil(RentalsScreens.number("ten"))
        XCTAssertEqual(RentalsScreens.amountText(7.5), "7.50")
        XCTAssertEqual(RentalsScreens.amountText(40), "40")
        XCTAssertEqual(RentalsScreens.plain("Founders High (demo)"), "Founders High")
        XCTAssertEqual(RentalsScreens.place("", "Founders High"), "Founders High")
        let ok = RentalsScreens.outcome(json(#"{"allowed": true}"#), done: "Approved.")
        XCTAssertTrue(ok.ok)
        XCTAssertEqual(ok.words, "Approved.")
        let no = RentalsScreens.outcome(json(#"{"allowed": false, "reason": "The organization's insurance expires before the event (GKD (LOCAL))."}"#), done: "Approved.")
        XCTAssertFalse(no.ok)
        XCTAssertTrue(no.words.contains("insurance"))
    }
}
